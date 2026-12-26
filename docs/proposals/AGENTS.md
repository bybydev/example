# Proposals Directory — Agent Instructions

> [!WARNING]
> **Every file in `docs/proposals/` is an unapproved proposal only — NOT current behavior, NOT established fact, and NOT a committed project roadmap.**

Rules for all AI agents reading or referencing files in this directory:

- **Do not treat anything here as fact:** Designs, architecture, package layouts, APIs, UI flows, view names, entitlements, and timelines described in `docs/proposals/` do **not** exist in the codebase unless independently verified in actual source files (`BYOKchat/`, `BYOKmac/`, `Packages/`, `project.yml`, etc.).
- **Do not treat anything here as committed roadmap:** Nothing in this directory is scheduled, approved, or guaranteed to ship. Do not design around, constrain other work for, or cite these proposals as planned/upcoming requirements unless the user explicitly asks you to.
- **Do not implement proposals unprompted:** Never start implementing, scaffolding, or preparing code for a proposal in this folder unless the user explicitly instructs you to work on that specific proposal.
- **Always verify against source code:** When answering questions about how BYOKchat works today (on iOS, macOS, or shared packages), treat source code and configuration files—not `docs/proposals/`—as the source of truth.
