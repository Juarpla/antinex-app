# Antinex

<!-- impeccable:product-schema 1 -->

## Platform

adaptive

## Stack

React Native in the foreground. Native Kotlin on Android and Swift on iOS.

## Users

People checking suspicious messages, links, or voice notes and preparing to act during an internet outage. Launch in the United States, with Peru, Colombia, Chile, Mexico, and Argentina as potential expansion markets.

## Product Purpose

Help people decide what to do when they receive a potentially fraudulent message or synthetic voice recording. Give them access to a local vault and a practical resilience plan during outages.

## Capabilities and Constraints

- Android checks eligible notifications with the user's permission and runs the background analysis without starting the JavaScript runtime.
- iOS analysis starts when users share or manually import content. Both platforms have manual verification.
- The local analysis, encrypted vault, incident history and log, and readiness checklist are available offline.
- The family safe word is for verification between people.
- Agnes provides a second opinion through a connected, user-initiated request with a minimized anonymized summary.
- US English and Latin American Spanish are in scope for the MVP. Validate detection separately by language and audio channel. An inconclusive result describes the limits of the evidence.
- The design prototypes use fictional examples. The mobile architecture, MVP model candidates, and Phase 3 visual direction are approved. See [the MVP implementation plan](docs/plan-mvp.md).

## Brand Commitments

Antinex. “Always awake. Even offline.” The displayed status should reflect the platform's actual coverage.

## Product Principles

- Give the user one actionable next step when a case needs attention.
- Keep the plan and key information within reach when connectivity fails.
- Explain what was observed and surface uncertainty plainly.
