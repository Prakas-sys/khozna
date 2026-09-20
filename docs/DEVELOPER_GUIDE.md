# Developer Setup & Operations Guide

This guide walks new developers through setting up, running, testing, and building the Khozna system.

---

## 1. Prerequisites

Ensure you have the following installed on your development machine:

- **Flutter SDK**: `>=3.19.0` (Dart `>=3.3.0`)
- **Node.js**: `>=18.0.0`
- **Git**
- **VS Code** (or Android Studio / Cursor)

---

## 2. Getting Started & Setup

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

## 3. Code Quality & Linter Checks

Run code analysis before committing:

```bash
# Flutter / Dart analysis
flutter analyze

# Admin Web Dashboard linter
cd admin_dashboard_web && npm run lint
```

---

## 4. AI Development Workflows

When pair-programming with AI assistants in this repository, you can trigger specialized workflows using slash commands:

- **`/plan`**: Create an implementation plan before making major code changes.
- **`/flutter-build`**: Incrementally diagnose and fix Dart compiler or analyzer errors.
- **`/code-review`**: Conduct an automated code review on your local changes.
