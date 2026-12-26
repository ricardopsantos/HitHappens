<p align="center">
   <img src="https://img.shields.io/badge/status-active-brightgreen">
<img src="https://img.shields.io/badge/Swift-6.4-orange.svg?style=flat">

<img src="https://img.shields.io/badge/Xcode-27.2-blue.svg">
<img src="https://img.shields.io/badge/version-2.1.0-blueviolet.svg">
</p>


# Index

* __About__: _Intro_ | _Features_ | _What's new in 2.1.0_
* __Architecture I__: _Overview_ | _Additional Modules_ | _Dependencies Manager_ 
* __Architecture II__: _Application_ | _Domain_ | _Core_ | _Common_ | _DesignSystem_ | _DevTools_
* __Tests__: _UI Tests_ | _Unit Tests_
* __Architecture Evaluation__
* __Misc__: _Design Language_ | _XcodeGen_ | _SwiftLint and SwiftFormat_  | _Profiling_ | _CI/CD_ | _Install_
	
# About 

___Hit Happens___ is an open [source app](https://en.wikipedia.org/wiki/Open_source), built using SwiftUI and available on __[AppStore](https://apps.apple.com/pt/app/hit-happens/id6670711255)__.

<center>
<img src=Source/_Documents/images/PreviewOnboarding.jpg width=800/>
</center>

## Intro 

_Hit Happens_ is a personal life-event tracking app. The idea is simple: you define **Trackers** (e.g. _"Went for a run"_, _"Had a coffee"_) and then tap them whenever the event happens. Each occurrence (called a **Log**) is timestamped and can optionally capture your current location. Over time you build a rich, searchable history of your habits and life moments, browsable via a list, a calendar heat-map, and a map.

It is built with __SwiftUI__ using __MVVM__, and was mainly designed to integrate various frameworks and features in a well-organized structure with support for __Unit Testing__ and __UI Testing__. It also makes use of tooling like __[XcodeGen](https://github.com/yonaskolb/XcodeGen)__, __[SwiftLint](https://github.com/realm/SwiftLint)__ and __[SwiftFormat](https://github.com/nicklockwood/SwiftFormat)__.

__SwiftUI__ because it is Apple's current standard and offers several advantages: a declarative syntax that simplifies UI design, real-time previews for faster iteration, and seamless integration with Swift for a unified coding experience, while also enabling cross-platform development with a single codebase, significantly reducing development time and effort.

__MVVM__ (Model-View-ViewModel) because it separates concerns by dividing code into _Model_, _View_, and _ViewModel_, making maintenance easier. It also improves testability by isolating the _ViewModel_ for _unit tests_, enhancing code reliability. It boosts reusability, allowing _ViewModels_ and _Views_ to be used across different contexts. Additionally, _MVVM_ simplifies data binding, integrating smoothly with _SwiftUI_ and _Combine_ for reactive and responsive user interfaces.

The navigation was inspired by [Modular Navigation in SwiftUI: A Comprehensive Guide](https://medium.com/gitconnected/modular-navigation-in-swiftui-a-comprehensive-guide-5eeb8a511583).

## Features

| Feature | Description |
|---|---|
| **Quick-log from Favorites** | Pin your most-used Trackers as favorites and log them in one tap from the home tab |
| **Categories** | Organise Trackers into 10 categories: Health, Lifestyle, Professional, Personal, Financial, Cultural, Entertainment, Social, Educational and Fitness |
| **Location tagging** | Optionally attach your GPS coordinates and a reverse-geocoded address to every Log |
| **Notes** | Add free-text notes to any Log for extra context |
| **Sound effects** | Assign a fun sound effect to each Tracker (air horn, applause, sad trombone, etc.) |
| **Calendar view** | Browse Logs by month; colour-coded dots per category show activity at a glance |
| **Map view** | Visualise location-tagged Logs on a map, filtered to the visible region |
| **Archive** | Hide Trackers you no longer use without deleting their history |
| **iCloud Sync** | Data syncs automatically across your devices via CloudKit |
| **Light / Dark mode** | Full support for the system appearance |
| **App version check** | Settings screen alerts you when a new version is available on the App Store |

## What's new in 2.1.0

- **Widgets, Siri and Control Center**: log an event from the Home Screen, the Lock Screen, Control Center, the Action button, or by asking Siri.
- **Insights**: when it last happened, how often it usually happens, and this month compared with the previous one.
- **Reminders**: optional, for each tracker, when something takes longer than usual.
- **Your data**: export to CSV, back up to a file (JSON) and restore it.
- **Log something from earlier**: press and hold a counter.
- **Search** also finds notes and places.
- **Spanish** translation. The permissions for notifications and location are only requested when needed.

## What's new in 2.0.0

- **Reworked navigation**: a new router (`Router` + `RouteView`) drives every tab, with a typed navigation path. This fixes the bug where an opened screen (e.g. a Tracker's details) appeared and then immediately bounced back.
- **iCloud-aware persistence**: if the iCloud-backed store cannot be loaded, the app falls back to a local-only store instead of failing.
- **Design system updates** across the tabs, onboarding, splash and settings screens.
- **Stability**: Core Data shares one model per model file and merges batch deletes into the context; thread-safe locks and dispatch queues were hardened.
- **Security**: certificate public-key pinning now supports RSA 2048/4096 and ECDSA P-256/P-384.
- **Tests**: flaky UI and unit tests fixed; the Common package tests build and pass; the Nimble dependency was removed.

## App Store

Texts, screenshots and icon for App Store Connect: [Documentation/AppStore](Documentation/AppStore/README.md).

## Architecture I


<center>
<img src=Source/_Documents/Graph_prety.viz.png width=800/>
</center>


### Overview

The app is built using _Clean Architecture_ principles and separation of concerns, ensuring a maintainable and scalable codebase. It leverages dependency injection and interfaces for easy testing and seamless implementation changes.

* __App (Hit Happens):__ The main application containing _Views_, _ViewModels_, _Managers_ (e.g., Analytics), _Assets_, and handling the app's life cycle.

* __Domain:__ Defines the app's _Models_ and _Interfaces_.

* __Core:__ Implements the business logic, such as storage, caching and API requests, defined in the _Domain_.

* __DesignSystem:__ Houses definitions for the app's Fonts, Colors, and Designables (reusable UI components).


### Additional Modules

There are 2 other modules not displayed for simplicity. 

* __Common:__ A utility toolbox containing helper extensions, property wrappers, and other utilities. It has its own unit tests and can be used in any project as it has no external package dependencies (the few third-party helpers it uses are embedded as source). More info at [https://github.com/ricardopsantos/Common](https://github.com/ricardopsantos/Common)
 
* __DevTools:__ Manages essentially app logs; it is a module known across all other modules to facilitate logging.

This modular structure ensures each component is focused on a specific responsibility, promoting clean, efficient, and easily testable code.

### Dependencies Manager 

As package dependencies manager was chosen [__Swift Package Manager__](https://www.swift.org/documentation/package-manager/), as it simplifies dependency management and project organization for Swift developers. Also, enables you to easily add, update, and manage third-party libraries and frameworks. Integrated seamlessly with Xcode, Swift Package Manager promotes modularity, improves build performance, and ensures that your dependencies are up-to-date, making it an essential tool for modern Swift development.

The app philosophy emphasizes avoiding the addition of large dependencies for simple tasks (e.g., using Alamofire for a basic REST GET method). Instead, we carefully selected only a few dependencies to handle complex or time-consuming (to implement) tasks:

* [__KeychainAccess__](https://github.com/kishikawakatsumi/KeychainAccess): _"KeychainAccess is a simple Swift wrapper for Keychain that works on iOS and macOS. Makes using Keychain APIs extremely easy and much more palatable to use in Swift."_
* [__TinyConstraints__](https://github.com/roberthein/TinyConstraints): _"TinyConstraints is the syntactic sugar that makes Auto Layout sweeter for human use."_
* [__CloudKitSyncMonitor__](https://github.com/ggruen/CloudKitSyncMonitor): observes the state of the Core Data + CloudKit sync, used to show the iCloud sync status.

_KeychainAccess_ and _TinyConstraints_ are embedded as source code inside _Common_ (`Common/Sources/3Party`), so _CloudKitSyncMonitor_ is the only package fetched by Swift Package Manager.

# Architecture II

The project is organized into several key directories/targets, each serving a specific purpose: __Application (Hit Happens)__, __Domain__, __Core__, __Common__, __DesignSystem__, __DevTools__, __UnitTests__ and __UITests__ 

## Application

<center>
<img src=Source/_Documents/images/Application.png width=800/>
</center>

It's the main application target. Contains the `Views` (scenes), `ViewModels` (glue between _Views_ and Logic), `Coordinators` (routing logic).

## Domain

<center>
<img src=Source/_Documents/images/Domain.png width=800/>
</center>

This target encapsulates the interface functionality of the application. By providing the _Models_ and _Protocols_, it defines what the app can do and the data structures to do it.

- __Repositories__: Local data storage protocols.
- __Services__: Bridge between _ViewModels_ and _Network_, where additional logic can be applied (e.g. caching)

## Core

<center>
<img src=Source/_Documents/images/Core.png width=800/>
</center>

This target implements the _Domain_ functionalities, providing essential components such as:

- __Network__: Remote communication implementations.
- __Repositories__: Local data storage implementations.
- __Services__: Bridge between _ViewModels_ and _Network_, where additional logic can be applied (e.g. caching)

Notably, `Services`, `Repositories` and `Network` are defined and implemented via _protocols_. The actual implementation is determined in the main app target, which is crucial for testing and ensuring scalable, maintainable code.

## Common

<center>
<img src=Source/_Documents/images/Common.png width=800/>
</center>

A shared framework that includes extensions and utility functions used across multiple targets, promoting code reuse and modularity. Should not depend on any other target, and should work seamlessly on any project. 

## DesignSystem

This target houses design-related components, ensuring a consistent and reusable visual style throughout the application. Also houses the applications _Colors_ and _Fonts_

<center>
<img src=Source/_Documents/images/DesignSystem.jpg width=800/>
</center>

## DevTools

Includes various development tools and utilities such as logging, facilitating smoother development and debugging processes.

<center>
<img src=Source/_Documents/images/DevTools.png width=800/>
</center>

# Architecture Evaluation (S.O.L.I.D. & MVVM)


- **Dependency Inversion (DIP)** — all cross-layer dependencies flow through protocols (`DataBaseRepositoryProtocol`, `AppConfigServiceProtocol`, `CloudKitServiceProtocol`, etc.). _ViewModels_ never import _Core_; _Core_ never imports _Application_.
- **Liskov Substitution (LSP)** — mock implementations exist for all service protocols (`AppConfigServiceMock`), and the test targets swap them in without changing any production code.
- **MVVM separation** — _Views_ never contain business logic; all state is owned by `@Published` properties on _ViewModels_. The _Coordinator_ pattern keeps routing completely outside of both _View_ and _ViewModel_.
- **Dependency injection** — `ConfigurationViewModel` is the single DI root, injected through the _SwiftUI_ environment, giving every screen access to production or test implementations.
- **Testability** — _ViewModels_ receive all their dependencies through a typed `Dependencies` struct, making unit testing straightforward without any singleton touching.

# Tests 

The app includes comprehensive testing coverage with both UI Tests and Unit Tests. These tests are designed to cover a wide range of daily development scenarios, ensuring the app's reliability and performance. Additionally, we have incorporated measure/performance tests to monitor and optimize the app's efficiency.

<img src=Source/_Documents/images/UnitTests_2.png width=800/> 

### UITesting

The app includes UI Tests for views and routing logic

<img src=Source/_Documents/images/UITests.jpg width=800/>

    
### Unit Testing (ViewModels & Services)

The app _ViewModels_ are built in a way that they can be tested.

<img src=Source/_Documents/images/UnitTestsVM.png width=800/>

The app _Services_ are built in a way that they can be tested.

<img src=Source/_Documents/images/UnitTestsServices.png width=800/>

# Misc

## iCloud Sync

<table>
<tr>
<td>
<center>
<img src=Source/_Documents/images/iCloud_sync1.jpg width=200/>
</center>

</td>
<td>
<center>
<img src=Source/_Documents/images/iCloud_sync2.jpg width=200/>
</center>
</td>
</tr>
</table>

## Light / Dark mode support 

<center>
<img src=Source/_Documents/images/PreviewDark.jpg width=800/>
</center>

<center>
<img src=Source/_Documents/images/PreviewLight.jpg width=800/>
</center>

## Design Language 

Design language in mobile apps refers to a set of guidelines and principles that define the visual and interactive style of an application. It includes elements like color schemes, typography, iconography, and spacing to ensure a cohesive and intuitive user experience. A well-defined design language helps maintain consistency, improve usability, and strengthen brand identity across different platforms and devices.

More about at [Adding a Design Language to your Xcode project.](https://medium.com/@ricardojpsantos/adding-a-design-language-to-your-xcode-project-fef5be39bef7)

### Custom Colors (for Light/Dark mode)

<img src=Source/_Documents/images/Colors.png width=800/>

### Custom Fonts 

<img src=Source/_Documents/images/Fonts.jpg width=800/>

### Custom Designables 

<img src=Source/_Documents/images/Designables.jpg width=800/>

##  XcodeGen

__XcodeGen__ streamlines project management by allowing you to generate Xcode project files from a simple YAML or JSON specification. This approach reduces merge conflicts, ensures consistency across teams, and makes it easier to version control project settings. By automating project setup, XcodeGen enhances productivity and maintains a cleaner, more organized codebase.


## SwiftLint and SwiftFormat

[SwiftLint](https://github.com/realm/SwiftLint) and [SwiftFormat](https://github.com/nicklockwood/SwiftFormat) are essential tools for maintaining code quality in Swift projects. SwiftLint enforces coding style and conventions by analyzing your code for potential issues and inconsistencies, ensuring adherence to best practices. SwiftFormat, on the other hand, automatically formats your Swift code to conform to a consistent style, making it more readable and maintainable. Together, they help streamline development workflows and uphold code standards across teams.

## Profiling

As of today, the project is free from memory [leaks](https://developer.apple.com/documentation/xcode/diagnosing-memory-thread-and-crash-issues-early), ensuring stable performance even with extended use.

<img src=Source/_Documents/images/Leaks.png width=800/>

The app maintains a minimal memory footprint, consistently staying around 50-60 MB after adding 50 new events and navigating through various screens.

<img src=Source/_Documents/images/MemoryPrint.jpg width=800/>

## CI/CD

A [GitHub Actions](.github/workflows/workflow.yml) workflow builds the app on every push to `main` and `dev*` branches and on pull requests to `main` (via `Source/Scripts/github_workflow_v1.sh`). Tests are run locally for now.

[Bitrise](https://bitrise.io), a mobile-focused CI/CD platform, was used to automate build, test and deployment workflows:

<center>
<img src=Source/_Documents/images/Bitrise_1.png width=800/>
</center>

<center>
<img src=Source/_Documents/images/Bitrise_2.png width=800/>
</center>

## Install 

__Requirements__: Xcode 27 (Swift 6.4 toolchain, code compiled in Swift 5 language mode), iOS 18.0+ deployment target. Optionally [XcodeGen](https://github.com/yonaskolb/XcodeGen) (via Homebrew) if you want to regenerate the project.

No need to install anything else, as all app dependencies are managed via [Swift Package Manager](https://www.swift.org/documentation/package-manager/).

However, the project can be fully rebuilt with `Source/makeProject.sh` (for a total cleanup and conflict fixing) using [XcodeGen](https://github.com/yonaskolb/XcodeGen). If you are not familiar with XcodeGen, please check [Avoiding merge conflicts with XcodeGen](https://medium.com/@ricardojpsantos/avoiding-merge-conflicts-with-xcodegen-a0e2a1647bcb).

The XcodeGen project specs live in `Source/Xcodegen`, and the helper scripts (project generation, linting, archiving) in `Source/Scripts`.

To run the tests, use the `HitHappens Dev` scheme (unit and UI tests) and the `Common` scheme (Common package tests), both on an iOS Simulator. `swift test` does not work for _Common_: it builds for macOS and the package depends on UIKit.

<img src=Source/_Documents/images/Install.png width=800/>