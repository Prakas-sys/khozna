# Developer Setup & Operations Guide

This guide walks developers through setting up, running, testing, building, and maintaining the Khozna system cleanly.

---

## 1. Prerequisites

Ensure you have the following installed on your development machine:

- **Flutter SDK**: `>=3.19.0` (Dart `>=3.3.0`)
- **Node.js**: `>=18.0.0`
- **Git**
- **VS Code** (or Android Studio / Cursor)

---

## 2. Minimalist Code Standards (Senior Developer Principle)

All code written in this repository must follow the **KISS (Keep It Simple)** and **YAGNI (You Aren't Gonna Need It)** principles:

- **Concise & Direct**: Solve problems with the minimum, cleanest code necessary. No bloated wrappers or over-engineered abstractions.
- **Surgical Edits**: Keep changes localized to the smallest footprint needed.
- **No AI Comment Clutter**: Do not write obvious syntax comments (e.g. `// Build method`). Comment only complex business logic.
- **Production-Ready**: 100% functional code with no stub placeholders or fake hardcoded data.

---

## 3. Getting Started & Setup

### A. Run the Flutter Mobile App (`lib/`)
```bash
# 1. Fetch Flutter dependencies
flutter pub get

# 2. Run the application (Desktop / Web / Mobile)
flutter run
```

### B. Run the Admin Web Dashboard (`admin_dashboard_web/`)
```bash
# 1. Navigate to the admin dashboard directory
cd admin_dashboard_web

# 2. Install dependencies
npm install

# 3. Start the local development server
npm run dev
```

### C. Run the MCP AI Server (`khozna-mcp/`)
```bash
# 1. Navigate to the MCP server directory
cd khozna-mcp

# 2. Start the MCP server
npm start
```

---

## 4. Code Quality & Linter Checks

Run code analysis before committing:

```bash
# Flutter / Dart analysis
flutter analyze

# Admin Web Dashboard linter
cd admin_dashboard_web && npm run lint
```
