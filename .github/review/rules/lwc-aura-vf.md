# LWC, Aura, and Visualforce rules

Scope: changed lines in `lwc/**`, `aura/**`, `*.page`, `*.component`. ESLint (`@salesforce/eslint-config-lwc`) and Prettier flag formatting and many style items: cite those once as `[tool]`. Security rules for UI (UI-B01..B05) are repeated in `security-metadata.md` with secure patterns; keep the IDs here.

## Blockers

| ID | Rule | How to detect | Fix | Evidence |
|---|---|---|---|---|
| UI-B01 | XSS vector | `innerHTML`/`outerHTML` with non-constant input; `lwc:dom="manual"` with content built from record data; `eval`/`new Function`; VF `escape="false"` or unencoded merge fields in JS/HTML contexts | Template bindings and `lightning-formatted-*`; in VF use `JSENCODE`, `HTMLENCODE`, `JSINHTMLENCODE`, `URLENCODE` for the right context | DOC |
| UI-B02 | Hardcoded IDs, credentials, tokens, or environment-specific endpoints in UI code | Same regexes as APX-B05/APX-B11 | Custom Labels, Custom Metadata, Named Credential via Apex | DOC |
| UI-B03 | UI calls Apex that lacks CRUD/FLS or sharing enforcement | Cross-reference the called `@AuraEnabled` method against APX-B02/B04; report on the Apex file | Fix the Apex | DOC |
| UI-B04 | Third-party scripts or resources loaded from non-allowlisted origins or at runtime | `loadScript` from an external URL; `<script src="http...">` | Ship the library as a static resource; HTTPS, explicit-host CSP Trusted Sites only | DOC |
| UI-B05 | Bypassing platform security boundaries | Reaching into another component's DOM; overriding or relying on `window` globals (`window.someFn` set or called from markup); breaking Lightning Web Security assumptions; inline `onclick="..."` strings in generated HTML | Public `@api` properties, events, Lightning Message Service, template event handlers | DOC |

## Majors

| ID | Rule | How to detect | Fix | Evidence |
|---|---|---|---|---|
| UI-M01 | Imperative Apex calls and wire adapters without error handling or user feedback, or with the raw error object shown | `.then()` with no `.catch()`; wire handler ignoring `error`; `JSON.stringify(error)` bound to the template | Handle loading, empty and error states; show `error.body?.message` or a generic message; log detail (SEC-B09) | process |
| UI-M02 | Mutating `@api` properties or wire results directly | Assignment to `this.recordId`, or editing wire data in place | Clone (`{...obj}`, `[...arr]`) | DOC |
| UI-M03 | Listeners, timers or subscriptions not cleaned up | `setInterval`/`setTimeout`/`subscribe`/`addEventListener` with no counterpart in `disconnectedCallback`; `disconnectedCallback` defined more than once (the last definition wins and the others never run) | Unsubscribe and clear in a single `disconnectedCallback` | DOC |
| UI-M04 | Accessibility failures | Missing labels or alt text; non-keyboard-operable controls; color-only meaning; missing ARIA where base components are not used | Labels, `alternative-text`, base components, `aria-*` | DOC |
| UI-M06 | Expensive work in getters or `renderedCallback` without a guard | Loops or object creation inside a getter; DOM updates that re-trigger render; filtering on every keystroke with no debounce | Compute once, cache, guard flag, debounce | process |
| UI-M07 | Wire or Apex calls inside loops or per-row in lists | Child component per row each calling Apex; `for` with `await` on Apex | Fetch once in the container and pass down | process |
| UI-M08 | Hardcoded user-visible strings where the repo uses Custom Labels | Literals in HTML/JS toasts and labels | `@salesforce/label/c.Name` | process |
| STD-M07 | LWC DOM access pattern | `document.querySelector`, `document.createElement`, `document.body`; direct style/class manipulation of elements outside the template; unnecessary `@track` on primitives or on arrays/objects reassigned wholesale | `this.template.querySelector`, template directives, reactive fields; for downloads use a `lightning-button` with `href` or an anchor in the template | DOC |
| STD-M06 | Dead code: unused imports, wires or methods in changed lines | `import` or `@wire` whose binding is never read | Delete | process |
| ARC-M02 | Business rules implemented in LWC JavaScript | Pricing, eligibility or status logic in the component | Move to a service; the UI calls it | process |
| ARC-M09 | New Aura component | New `aura/**` bundle | Use LWC unless an Aura-only capability is required and documented | DOC |
| ARC-M10 | LWC structure | Presentational component calls Apex or wire directly; duplicated state across parent and child; sibling components coupled through DOM queries instead of events or LMS | Container/presentational split; events; LMS | process |

## Minors

| ID | Rule |
|---|---|
| UI-m01 | Custom markup where a base Lightning component exists; hardcoded colors instead of styling hooks; naming and file-structure deviations; leftover `console.log`/`console.error` (SEC-B09 when it logs record data or IDs); outdated SLDS utility classes where the linter suggests replacements |

## LWC standards

- One component, one job. Data access in containers; presentational components get data through `@api` properties and emit events.
- Prefer base Lightning components. Handle loading, empty and error states for every wire or imperative call.
- Non-reactive state (plain `Set`, `Map`, class fields) never drives rendering; if the UI must reflect it, make it a reactive field.
- Export data (CSV, XLSX) escapes cells starting with `=`, `+`, `-`, `@` (LEAD-27) and does not revoke an object URL before the download has started.
- ESLint and Prettier must pass; do not disable rules inline without a reason comment.

## Example

Bad: HTML built from record data, global function in markup, duplicate lifecycle hook.

```javascript
renderTimeline(opps) {
    let html = '';
    opps.forEach(o => { html += `<div>${o.Name}</div><button onclick="window.open('${o.Id}')">View</button>`; });
    this.template.querySelector('[data-id="root"]').innerHTML = html;
}
disconnectedCallback() { unsubscribe(this.subscription); }
disconnectedCallback() { /* second definition replaces the first */ }
```

Good: template iteration, event handlers, one cleanup hook.

```html
<template for:each={opportunities} for:item="opp">
    <div key={opp.Id}>
        <lightning-formatted-text value={opp.Name}></lightning-formatted-text>
        <lightning-button label="View" data-id={opp.Id} onclick={handleView}></lightning-button>
    </div>
</template>
```

```javascript
disconnectedCallback() {
    unsubscribe(this.subscription);
    clearInterval(this.refreshTimer);
}
```

## Not findings

- Style already enforced and passing in ESLint/Prettier.
- Naming in untouched lines.
- Base-component accessibility (labels on `lightning-input` with `label` set).

See `apex-tests.md` for Jest expectations (UI-M05).
