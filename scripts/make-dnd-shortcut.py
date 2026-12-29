#!/usr/bin/env python3
"""Builds and signs Resources/Maccydoro Focus Switch.shortcut.

macOS has no public API to switch Focus, but the "Set Focus" action in Shortcuts can.
The signed file is kept in Resources, so run this only after changing the actions
below. People who already added the shortcut have to add the new one, so change its
name too (here and in FocusShortcut.swift). Signing needs a Mac signed in to iCloud.

Input:  "on" or "off" for Do Not Disturb, "set:<name>" to turn on the Focus with that
        name, or "current" to change nothing.
Output: "focus:<name>" with the Focus that is on afterwards, or "focus:" for none.
"""

import pathlib
import plistlib
import subprocess
import tempfile
import uuid

OUTPUT = pathlib.Path(__file__).parent.parent / "Resources" / "Maccydoro Focus Switch.shortcut"
COMMENT = (
    "Used by the Maccydoro menu bar app to switch Do Not Disturb and restore your last Focus. "
    "Keep this shortcut and its name, or the option in Maccydoro stops working."
)


def new_id():
    return str(uuid.uuid4()).upper()


def action(name, **parameters):
    return {
        "WFWorkflowActionIdentifier": f"is.workflow.actions.{name}",
        "WFWorkflowActionParameters": parameters,
    }


def attachment(**value):
    return {"Value": value, "WFSerializationType": "WFTextTokenAttachment"}


def result_of(action_id, name):
    return {
        "Type": "Variable",
        "Variable": attachment(Type="ActionOutput", OutputUUID=action_id, OutputName=name),
    }


def text_with(prefix, action_id, name):
    """The prefix followed by the result of an earlier action."""
    return {
        "Value": {
            "string": prefix + "\ufffc",
            "attachmentsByRange": {
                f"{{{len(prefix)}, 1}}": {"Type": "ActionOutput", "OutputUUID": action_id, "OutputName": name},
            },
        },
        "WFSerializationType": "WFTextTokenString",
    }


def when_text(condition, value, *then):
    group = new_id()
    return [
        action("conditional", GroupingIdentifier=group, WFControlFlowMode=0, WFCondition=condition,
               WFConditionalActionString=value, WFInput=result_of(text_id, "Text")),
        *then,
        action("conditional", GroupingIdentifier=group, WFControlFlowMode=1),
        action("conditional", GroupingIdentifier=group, WFControlFlowMode=2),
    ]


IS, BEGINS_WITH = 4, 8
text_id, name_id, focus_id = new_id(), new_id(), new_id()

# "Set Focus" switches Do Not Disturb when no other Focus is named.
actions = [
    action("comment", WFCommentActionText=COMMENT),
    action("detect.text", UUID=text_id, WFInput=attachment(Type="ExtensionInput")),
    *when_text(IS, "on", action("dnd.set", Enabled=1)),
    *when_text(IS, "off", action("dnd.set", Enabled=0)),
    *when_text(
        BEGINS_WITH, "set:",
        action("text.replace", UUID=name_id, WFInput=text_with("", text_id, "Text"),
               WFReplaceTextFind="set:", WFReplaceTextReplace=""),
        action("dnd.set", Enabled=1, FocusModes=attachment(
            Type="ActionOutput", OutputUUID=name_id, OutputName="Updated Text")),
    ),
    action("dnd.getfocus", UUID=focus_id),
    action("output", WFOutput=text_with("focus:", focus_id, "Current Focus")),
]

workflow = {
    "WFWorkflowActions": actions,
    "WFWorkflowClientVersion": "2607.0.4",
    "WFWorkflowMinimumClientVersion": 900,
    "WFWorkflowMinimumClientVersionString": "900",
    "WFWorkflowIcon": {"WFWorkflowIconGlyphNumber": 59511, "WFWorkflowIconStartColor": 4282601983},
    "WFWorkflowImportQuestions": [],
    "WFWorkflowTypes": [],
    "WFQuickActionSurfaces": [],
    "WFWorkflowHasShortcutInputVariables": True,
    "WFWorkflowInputContentItemClasses": ["WFStringContentItem", "WFGenericFileContentItem"],
    "WFWorkflowOutputContentItemClasses": ["WFStringContentItem"],
}

OUTPUT.parent.mkdir(exist_ok=True)
with tempfile.TemporaryDirectory() as folder:
    unsigned = pathlib.Path(folder) / "unsigned.shortcut"
    unsigned.write_bytes(plistlib.dumps(workflow, fmt=plistlib.FMT_BINARY))
    subprocess.run(
        ["shortcuts", "sign", "--mode", "anyone", "--input", unsigned, "--output", OUTPUT], check=True)
print(f"Wrote {OUTPUT}")
