# Review profile

- File: review-profile.md
- Topic: Settings of the code review for this project – components, conventions, accepted risks
- Author: Kim Sieber (written with Claude)
- Created: 2026-12-25

Binding for every code review of this repository. The date of the last change is kept by git.

## Components

| Component | Path | Profile | Exposure today | Data classes |
|---|---|---|---|---|
| app | Schreibwerk/, Konfiguration/, Schreibwerk.xcodeproj/, SchreibwerkTests/, SchreibwerkUITests/ | mobile-ios | TestFlight (testers); App Store planned | personal notes (handwriting, text, images, PDF files), recognised text of the notes, device-local settings |
| kern | Pakete/SchreibwerkKern/ | library | embedded in the app; source public (MIT) | personal notes as opaque data, recognised text, sync log entries |
| design | Pakete/WerkDesign/ | library | embedded in the app; source public (MIT) | none |
| tools | Werkzeuge/ | cli-tool | developer machine only; source public (MIT) | source code and test results; sync logs of a storage folder when protokolle_pruefen.py is pointed at one |

## Settings

| Key | Value |
|---|---|
| Output | Documentation/Intern/reviews |
| Identifier language | English |
| File header fields | file, topic, author, created |
| Production data | personal notes in a folder chosen by the user, possibly at a cloud provider |

The project keeps one date per file header (created); the date of the last change is kept by git.

## Accepted risks

| Finding ID | Reason | Accepted on | Review by |
|---|---|---|---|
| S8-03b6791c | The lock does not encrypt files: it protects the view into the app, the files in the storage folder stay readable in the Files app. Documented design (Gesamtkonzept, section 4.11); since version 0.6.1 the settings say so where the lock is switched on. File protection would need an encrypted format and is a format decision. | 2026-12-25 | 2027-06-30 |
