# ISE GUI configuration

Everything in this file was done in the Cisco ISE web interface (Cisco DevNet sandbox, node `ise-1`).
ISE is configured with clicks, not commands, so each stage is a table of the exact values used.
Menu names are the page titles shown in ISE.

The RADIUS shared secret is not published. It is set on the network device page and typed once in WSL.

---

## Stage 1 · Deployment (checked, not changed)

Page: **Administration · System**, tab **Deployment**.

| Node | Role(s) | Personas | Services | Node status |
|---|---|---|---|---|
| `ise-1` | PRI(A), PRI(M) | Administration, Monitoring, Policy Service, pxGrid | SESSION, PROFILER | green |
| `ise-2` | SEC(A), SEC(M) | Administration, Monitoring, Policy Service, pxGrid | SESSION, PROFILER | green |

Nothing was edited here. Failover was not tested.

---

## Stage 2 · Network device

Page: **Administration · Network Resources**, tab **Network Devices**, button **Add**.

| Field | Value |
|---|---|
| Name | `WSL-Test-Switch` |
| IP Address | `192.168.254.11` |
| Mask | `32` |
| Device Profile | `Cisco` |
| Location | All Locations |
| IPSEC | No |
| Device Type | All Device Types |
| RADIUS Authentication Settings | ticked |
| Protocol | RADIUS |
| Shared Secret | set to a lab-only value (not published) |
| CoA Port | `1700` (default) |
| DTLS Required | not ticked |

`192.168.254.11` is the Cisco Secure Client VPN address of the laptop (Client IPv4 in the client statistics).

**Mistake corrected:** the entry was first saved with `192.168.54.11` (one digit missing). ISE dropped the requests
with failure reason `11007 Could not locate Network Device or AAA Client`. The IP was corrected to `192.168.254.11`.

---

## Stage 3 · Endpoint identity groups

Page: **Administration · Identity Management**, tab **Groups**, **Endpoint Identity Groups**.

| Group | How it was obtained |
|---|---|
| `Corporate_Laptops` | did not exist in this sandbox deployment, created |
| `GuestEndpoints` | existing ISE group, used as it is |

---

## Stage 4 · Test endpoints

Page: **Administration · Identity Management**, tab **Identities**, **Endpoints**, button **Add**.

| MAC address | Static Group Assignment | Identity Group Assignment | Description |
|---|---|---|---|
| `AA:BB:CC:00:00:01` | ticked | `Corporate_Laptops` | Test corporate laptop |
| `AA:BB:CC:00:00:02` | ticked | `GuestEndpoints` | (empty) |

The MAC addresses are invented test values.

---

## Stage 5 · Library condition

Opened from the plus sign in the Conditions column of the new rule (window **Conditions Studio**).

| Field | Value |
|---|---|
| Attribute | `IdentityGroup · Name` |
| Operator | `Equals` |
| Value | `Endpoint Identity Groups:Corporate_Laptops` |
| Saved as | new Library Condition `Corporate_Laptops_Group` |

Then the **Use** button at the bottom of the window applies it to the rule.

> **Gotcha:** the window is taller than a small screen. If the browser is not zoomed out, the Use button is out of view.
> Closing the window with the X shows "Discard changes you have made?" and a new, unapplied condition is lost.

---

## Stage 6 · Authorization rule

Page: **Policy · Policy Sets**, row **Default**, section **Authorization Policy**.

| Field | Value |
|---|---|
| Rule Name | `Permit_Corporate_Laptops` |
| Position | first rule in the list |
| Condition | library condition `Corporate_Laptops_Group` |
| Profile | `PermitAccess` |
| Security Groups | none |
| Status | Enabled |

The policy page's own **Save** button (bottom right) must be clicked, otherwise nothing is stored.
The heading changed to **Authorization Policy (13)**.

---

## Stage 7 · Catch-all rule switched off

Same page, row `Basic_Authenticated_Access` (condition `Network_Access_Authentication_Passed`, profile `PermitAccess`).

| Field | Before | After |
|---|---|---|
| Status | Enabled | Disabled |

Changed with the status circle in the row (choices: Enabled, Disabled, Monitor), then **Save** on the policy page.
The last rule, `Default` (result `DenyAccess`), was not touched.

---

## Stage 8 · Group change test

Page: **Context Visibility · Endpoints**, open `AA:BB:CC:00:00:01`, pencil icon (Edit), window **Edit Endpoint**.

| Field | Before | After |
|---|---|---|
| Identity Group Assignment | `Corporate_Laptops` | `GuestEndpoints` |

Then **Save**. The description was left as it was.

---

## Expected results

| Situation | `...01` (corporate) | `...02` (guest) |
|---|---|---|
| New rule saved, catch-all enabled | Accept (new rule) | Accept (catch-all) |
| Catch-all disabled | Accept (new rule) | Reject (`Default`, DenyAccess) |
| `...01` moved to `GuestEndpoints` | Reject (`Default`, DenyAccess) | Reject (`Default`, DenyAccess) |

---

## Verification

| Where in ISE | What to look at |
|---|---|
| **Operations · RADIUS**, tab **Live Logs** | One row per request. The Details icon (tiny page with a magnifier) opens Overview and Steps |
| **Operations · RADIUS**, **RADIUS Drops** counter | Opens the drop details when ISE does not know the sender |
| **Policy · Policy Sets**, `Default`, Authorization Policy | Rule order, status and the Hits column |
| **Context Visibility · Endpoints** | MAC, username, authentication and authorization policy, failure reason |
| **Administration · System**, **Deployment** | Node roles and status |

ISE shows times in UTC. South Africa is UTC+2.
