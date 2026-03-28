# Time Machine Inspector

SwiftUI menu bar app for inspecting macOS Time Machine status.

Derived from [Bandwidther](https://github.com/simonw/bandwidther).

## Features

- View Time Machine backup destinations
- List local APFS snapshots
- Trigger a manual backup from the menu bar

## Building

```bash
git clone git@github.com:simonw/bandwidther.git timemachineinspector
cd timemachineinspector
# Repurpose code...
swiftc -parse-as-library -framework SwiftUI -framework AppKit -o TimeMachineInspector TimeMachineInspectorApp.swift
./TimeMachineInspector
```

