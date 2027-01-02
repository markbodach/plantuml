# Production Distribution Bundle

Generated PlantUML distribution assets from the source include tree.

## Core Bundle

* Compiled bundle: **`all.puml`**

## Theme Bundles

Themes are compiled to `theme-<theme-name>.puml`.

## Build Metadata

* Generated on: **2027-01-02 12:52:33 EST**
* Build ID (UTC): **20270102T175233Z**
* Build commit hash: **ef6ed733da8abd5f2290b86be1b0f35d2b465c25**
* Build commit message: **presets v18**

Each generated bundle publishes independent PlantUML globals:

* Core: `$MB_ALL_VERSION`, `$MB_ALL_COMMIT`, `$MB_ALL_COMMIT_MESSAGE`, `$MB_ALL_BUILD_ID`.
* Theme (e.g. OntarioHealth): `$MB_THEME_ONTARIOHEALTH_VERSION`, `$MB_THEME_ONTARIOHEALTH_COMMIT`, `$MB_THEME_ONTARIOHEALTH_COMMIT_MESSAGE`, `$MB_THEME_ONTARIOHEALTH_BUILD_ID`.
* Legacy global names `$MBpumlVersion` and `$MBpumlCommit` are emitted in core only.

## Usage

```plantuml
@startuml
!define MBpuml https://markbodach.github.io/plantuml
!includeurl MBpuml/all.puml
!includeurl MBpuml/theme-ontariohealth.puml
Register_Lib_All("OntarioHealth")
Load_Lib_All()
!log CORE_BUILD=[$MB_ALL_BUILD_ID]
!log THEME_BUILD=[$MB_THEME_ONTARIOHEALTH_BUILD_ID]
@enduml
```
