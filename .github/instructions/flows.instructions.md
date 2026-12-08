---
applyTo: "**/*.flow-meta.xml,**/*.validationRule-meta.xml"
---
Flow standards: no Get/DML/Subflow in loops; entry criteria on every record-triggered flow; fault paths on all DML, callouts, and actions; no hardcoded IDs; describe the flow and non-obvious elements; check order of execution against existing triggers and flows on the object; give validation rules a bypass. See `.github/review/rules/flows-declarative.md`.
