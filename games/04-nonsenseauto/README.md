# nonsenseauto

Roblox idle collection game with original absurd characters ("brainrot" style).
Players buy random characters from the Chaos Belt, place them on pedestals in their base,
collect cash from their vault, fuse 2 identical ones into Giants and Colossals, and rebirth
for permanent income bonuses.

- Game design and roadmap: [docs/PLANO.md](docs/PLANO.md) (Portuguese)
- Developer notes: [CLAUDE.md](CLAUDE.md)

## Setup

```bash
rokit install          # installs rojo, stylua, selene
rojo serve             # then connect the Rojo plugin in Studio
```

Lint and format before committing:

```bash
stylua src
selene src
```

Icons for game passes and products: `powershell -File tools/make-icons.ps1` (writes to `assets/icons`).
