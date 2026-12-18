#!/usr/bin/env python3
"""Usage: strip_sim_widgets.py SIM_DIR   (a shut-down simulator device folder)

Removes home-screen and Today View widgets from the device's SpringBoard IconState.plist before it boots; apps and
folders stay. Evidence (main 5e1d2d87, Build & Test 50376144527 job 155415575342): with the cached device booted,
SpringBoard 72-87 % + WidgetRenderer_Default 48-90 % topped the host every minute of the unit Test step at load
418-443, and the launchd stage was topped by widget extensions (PhotosReliveWidget, GeneralMapsWidget,
CalendarWidgetExtension, AccessibilityControlsExtension 96.8 %). Widget renderers have no launchd label to boot out
(boot-simulator.sh), so the widgets themselves go. Lists the SpringBoard files so a run shows where the layout lives
if this one has no widgets. Never fails the job: CI keeps going with whatever the device had.
"""
import os
import plistlib
import sys

WIDGET_KEYS = ("gridSize", "extensionBundleIdentifier", "kind", "elements")


def is_folder(item):
    return item.get("listType") == "folder" or "iconLists" in item


def is_widget(item):
    if not isinstance(item, dict) or is_folder(item):
        return False
    return any(k in item for k in WIDGET_KEYS) or item.get("iconType") in ("custom", "widget", "stack")


def names(item):
    found = []
    for key in ("extensionBundleIdentifier", "containerBundleIdentifier"):
        if isinstance(item.get(key), str):
            found.append(item[key])
            break
    for child in item.get("elements", []) if isinstance(item.get("elements"), list) else []:
        if isinstance(child, dict):
            found.extend(names(child))
    return found


def strip(node, removed):
    """Returns node with every widget dict removed from its lists, recursively; appends removed names."""
    if isinstance(node, list):
        kept = []
        for item in node:
            if is_widget(item):
                removed.append(", ".join(names(item)) or "unnamed widget")
            else:
                kept.append(strip(item, removed))
        return kept
    if isinstance(node, dict):
        return {k: strip(v, removed) for k, v in node.items()}
    return node


def list_files(springboard):
    for root, _, files in os.walk(springboard):
        for name in sorted(files)[:60]:
            path = os.path.join(root, name)
            try:
                size = os.path.getsize(path)
            except OSError:
                size = -1
            print(f"  {os.path.relpath(path, springboard)} {size} B")


def main(sim_dir):
    springboard = os.path.join(sim_dir, "data", "Library", "SpringBoard")
    removed = []
    if not os.path.isdir(springboard):
        print(f"No SpringBoard folder at {springboard}")
    else:
        print(f"SpringBoard files in {springboard}:")
        list_files(springboard)
        path = os.path.join(springboard, "IconState.plist")
        if os.path.isfile(path):
            try:
                with open(path, "rb") as f:
                    raw = f.read()
                fmt = plistlib.FMT_BINARY if raw.startswith(b"bplist") else plistlib.FMT_XML
                state = plistlib.loads(raw)
                if isinstance(state, dict):
                    print(f"IconState keys: {', '.join(sorted(state))}")
                stripped = strip(state, removed)
                if removed:
                    data = plistlib.dumps(stripped, fmt=fmt)   # build first: a failed dump leaves the file whole
                    with open(path + ".tmp", "wb") as f:
                        f.write(data)
                    os.replace(path + ".tmp", path)
            except Exception as error:  # evidence only: never fail the job
                print(f"::warning title=widgets::IconState.plist not stripped: {error}")
                removed = []
    detail = f" ({'; '.join(removed)})" if removed else ""
    print(f"::notice title=prepare::Widgets stripped: {len(removed)}{detail[:400]}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]) if len(sys.argv) == 2 else 0)
