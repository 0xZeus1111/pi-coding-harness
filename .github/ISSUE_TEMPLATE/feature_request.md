name: 💡 Feature / idea
description: New gate, extension behavior, template surface
labels: ["enhancement"]
body:
  - type: textarea
    attributes:
      label: Scenario
      description: >
        What were you doing, what did the harness fail to catch or force you to do manually?
        Consequential decisions belong here too — we like invariants, not pile-ups
        (see README "What makes it different" before proposing a framework).
    validations: { required: true }
  - type: textarea
    attributes:
      label: Proposed behavior
      description: What should change, and how would we verify it went right (exit code? test?)?
    validations: { required: true }
  - type: dropdown
    attributes:
      label: Would you send a PR?
      options: [Yes, Maybe, No — just describing]
