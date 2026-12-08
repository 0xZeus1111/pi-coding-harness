name: 🐛 Bug report
description: A gate misbehaves, interception misses, docs contradict reality
labels: ["bug"]
body:
  - type: textarea
    attributes:
      label: What happened
      description: Expected vs actual. One sentence if you can.
    validations: { required: true }
  - type: textarea
    attributes:
      label: Reproduction
      description: >
        Commands and output. Please attach `bash scripts/verify.sh` (or deliver.sh) output —
        this repo's own doctrine applies: show evidence, exit codes welcome.
      render: shell
    validations: { required: true }
  - type: input
    attributes:
      label: Environment
      description: OS, pi version (`pi --version`), harness version (package.json or git tag)
      placeholder: macOS 15.x · pi 1.7.0 · harness 0.1.0
  - type: textarea
    attributes:
      label: Notes
      description: Workarounds tried, related issues, anything else
