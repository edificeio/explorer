# Edifice Explorer

Explorer App

## Getting Started

### Install

Install all dependencies.

```bash
pnpm install
```

## Dev

```bash
pnpm dev
```

### [Server Options](https://vitejs.dev/config/server-options.html)

You can configure Vite Proxy with backend routes needed for development inside `vite.config.ts`

```bash
const proxy = {
  "/example": proxyObj,
}
```

### Absolute Imports

You should use absolute imports in your app

```bash
Replace ../components/* by ~/components/*
```

Configure your paths `tsconfig.json`:

> Telling TypeScript how to resolve import path:

```bash
"paths": {
  "~/*": ["src/*"]
}
```

### Lint

Detect ESlint issues

```bash
pnpm lint
```

### Prettier

Format code

```bash
pnpm format
```

### Pre-commit

When committing your work, the husky hook `frontend/.husky/pre-commit` runs `pnpm run pre-commit` (`lint-staged`) then `pnpm run build`:

> lint-staged starts lint + prettier

```bash
pnpm pre-commit
```

## Build

Vite build of the app, then of the library (`vite build && vite build --mode lib`, no TypeScript check)

```bash
pnpm build
```

## Preview

```bash
pnpm preview
```

## License

This project is licensed under the AGPL-3.0 license.
