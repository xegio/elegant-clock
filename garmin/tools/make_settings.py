#!/usr/bin/env python3
"""Write strings.xml, properties.xml and settings.xml from one list of fields.

The field numbers must match the constants in source/Fields.mc.
Run from garmin/: python3 tools/make_settings.py
"""
import os
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

FIELDS = [  # (number, string id, label)
    (0, "FieldNone", "Nothing"),
    (1, "FieldHeartRate", "Heart rate"),
    (2, "FieldSteps", "Steps"),
    (3, "FieldBattery", "Battery"),
    (4, "FieldBodyBattery", "Body Battery"),
    (5, "FieldStress", "Stress"),
    (6, "FieldCalories", "Calories"),
    (7, "FieldFloors", "Floors climbed"),
    (8, "FieldIntensity", "Intensity minutes"),
    (9, "FieldDate", "Date"),
    (10, "FieldTemperature", "Temperature"),
    (11, "FieldSun", "Sunrise and sunset"),
    (12, "FieldAltitude", "Altitude"),
    (13, "FieldNotifications", "Notifications"),
    (14, "FieldRecovery", "Recovery time"),
    (15, "FieldPulseOx", "Pulse Ox"),
    (16, "FieldRespiration", "Respiration"),
    (17, "FieldSolar", "Solar intensity"),
    (18, "FieldDistance", "Distance today"),
]

SLOTS = ["Top", "Upper right", "Right", "Lower right", "Bottom", "Lower left", "Left", "Upper left"]
SLOT_DEFAULTS = [9, 0, 2, 0, 3, 0, 1, 0]   # date top, steps right, battery bottom, heart rate left

OPTIONS = [  # (property, title id, title, default, [(value, string id, label)])
    ("FieldDodge", "DodgeTitle", "When a hand crosses a field", 0,
     [(0, "DodgeFade", "Fade it"), (1, "DodgeHide", "Hide it")]),
    ("FieldColor", "ColorTitle", "Field color", 0,
     [(0, "ColorGray", "Soft gray"), (1, "ColorWhite", "White"), (2, "ColorRed", "Hour red")]),
    ("FieldStyle", "StyleTitle", "Field style", 0,
     [(0, "StyleGlass", "Glass tiles"), (1, "StylePlain", "Plain")]),
    ("SecondHand", "SecondsTitle", "Second hand", 1,
     [(0, "SecondsOff", "Off"), (1, "SecondsWake", "After a wrist turn")]),
]


def main():
    strings = ['<strings>', '    <string id="AppName">Elegant Clock</string>',
               '    <string id="SettingsTitle">Elegant Clock</string>']
    for i, name in enumerate(SLOTS):
        strings.append(f'    <string id="Slot{i}Title">{escape(name)}</string>')
    for _, sid, label in FIELDS:
        strings.append(f'    <string id="{sid}">{escape(label)}</string>')
    for _, tid, title, _, values in OPTIONS:
        strings.append(f'    <string id="{tid}">{escape(title)}</string>')
        for _, sid, label in values:
            strings.append(f'    <string id="{sid}">{escape(label)}</string>')
    strings.append('</strings>')

    props = ['<properties>']
    for i, d in enumerate(SLOT_DEFAULTS):
        props.append(f'    <property id="Slot{i}" type="number">{d}</property>')
    for prop, _, _, d, _ in OPTIONS:
        props.append(f'    <property id="{prop}" type="number">{d}</property>')
    props.append('</properties>')

    settings = ['<settings>']
    for i in range(len(SLOTS)):
        settings.append(f'    <setting propertyKey="@Properties.Slot{i}" title="@Strings.Slot{i}Title">')
        settings.append('        <settingConfig type="list">')
        for num, sid, _ in FIELDS:
            settings.append(f'            <listEntry value="{num}">@Strings.{sid}</listEntry>')
        settings.append('        </settingConfig>')
        settings.append('    </setting>')
    for prop, tid, _, _, values in OPTIONS:
        settings.append(f'    <setting propertyKey="@Properties.{prop}" title="@Strings.{tid}">')
        settings.append('        <settingConfig type="list">')
        for num, sid, _ in values:
            settings.append(f'            <listEntry value="{num}">@Strings.{sid}</listEntry>')
        settings.append('        </settingConfig>')
        settings.append('    </setting>')
    settings.append('</settings>')

    out = {
        "resources/strings/strings.xml": strings,
        "resources/settings/properties.xml": props,
        "resources/settings/settings.xml": settings,
    }
    for rel, lines in out.items():
        path = os.path.join(ROOT, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as f:
            f.write("\n".join(lines) + "\n")
        print("wrote", rel)


if __name__ == "__main__":
    main()
