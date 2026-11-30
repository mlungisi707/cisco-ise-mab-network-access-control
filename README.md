<div align="center">

<img src="https://capsule-render.vercel.app/api?type=waving&color=0:0f2027,50:203a43,100:2c5364&height=230&section=header&text=CISCO%20ISE%20ACCESS%20CONTROL&fontSize=46&fontColor=ffffff&fontAlignY=38&desc=RADIUS%20%C2%B7%20MAB%20%C2%B7%20AUTHORIZATION%20POLICY%20%C2%B7%20GROUP%20CONTROL&descSize=20&descAlignY=60" width="100%" alt="banner"/>

![Platform](https://img.shields.io/badge/Platform-Cisco%20DevNet%20Sandbox-0A66C2?style=for-the-badge)
![ISE](https://img.shields.io/badge/NAC-Cisco%20ISE%20Two%20Nodes-0E8A6D?style=for-the-badge)
![RADIUS](https://img.shields.io/badge/Protocol-RADIUS%20%C2%B7%20MAB-8957E5?style=for-the-badge)
![Policy](https://img.shields.io/badge/Policy-Group--Based%20Authorization-D73A49?style=for-the-badge)
![Client](https://img.shields.io/badge/Test%20Client-WSL%20radclient-F08C00?style=for-the-badge)
![Evidence](https://img.shields.io/badge/Evidence-17%20Figures-1F6FEB?style=for-the-badge)

**A two-node Cisco ISE deployment decides who gets network access: a corporate laptop is accepted, a guest laptop is rejected, and every claim in this README is backed by a figure.**

</div>

---

<a id="contents"></a>
## 📑 Contents

1. [🧭 Network design](#s01)
2. [🧱 Foundation: deployment, VPN address and test switch](#s02)
3. [📬 The catch-all problem](#s03)
4. [🔎 The new rule](#s04)
5. [🛡️ Proof: accepted and rejected](#s05)
6. [🌐 One group change flips the result](#s06)
7. [🧰 Troubleshooting matrix](#s07)
8. [📝 Design decisions and notes](#s08)
9. [📂 Repository structure](#repo)

---

## 🎯 At a glance

| Skill | What was built | Proof (figures) |
|---|---|---|
| ISE deployment | Two nodes: `ise-1` primary, `ise-2` secondary, both healthy | 02 |
| RADIUS client path | WSL test client over VPN, registered in ISE as `WSL-Test-Switch` | 03, 04, 05 |
| MAB baseline | Catch-all rule lets any known MAC in, even a guest | 06, 07 |
| Authorization policy | New first rule for group `Corporate_Laptops`, catch-all disabled | 08, 09 |
| Positive and negative tests | Corporate laptop accepted, guest laptop rejected | 10, 11, 12 |
| Group-driven access | Same MAC moved between groups gives a different result | 13, 14, 15, 16, 17 |

> **Scope, said honestly:** this lab proves **MAC Authentication Bypass (MAB)** using RADIUS requests sent from a test client in WSL. There is no physical switch, no 802.1X and no TrustSec in it. See [section 08](#s08) for what that means.

---

<a id="s01"></a>
## 🧭 01 · Network design

![Section](https://img.shields.io/badge/Test%20Client%20%C2%B7%20VPN%20%C2%B7%20Two%20ISE%20Nodes-0A66C2?style=for-the-badge)

**What it is.** Cisco ISE is a policy server. A network switch asks it, over RADIUS, "may this device connect?". For MAB the switch sends the device's MAC address and ISE answers Accept or Reject. The sandbox has no switch, so a Linux test client (`radclient`, running in WSL) sends the same kind of request: `Service-Type = Call-Check` and the MAC in `Calling-Station-Id`. The exact commands are in [`configs/wsl-test-client.sh`](configs/wsl-test-client.sh).

<p align="center">
  <img src="images/01-topology.png" alt="Logical topology of the lab" width="95%">
</p>
<p align="center"><em>Figure 01 · Logical topology: the WSL client sends RADIUS requests through the VPN to ise-1, and the authorization policy decides Accept or Reject.</em></p>

| Component | Address / name | Role |
|---|---|---|
| ISE node 1 | `ise-1`, `10.10.20.77` | Primary admin and monitoring node; receives the RADIUS requests in this lab |
| ISE node 2 | `ise-2` | Secondary admin and monitoring node |
| Test switch | `WSL-Test-Switch`, `192.168.254.11` (VPN address) | Sends the requests; registered in ISE as a network device |
| Corporate laptop (test) | MAC `AA:BB:CC:00:00:01` | Endpoint in group `Corporate_Laptops` |
| Guest laptop (test) | MAC `AA:BB:CC:00:00:02` | Endpoint in group `GuestEndpoints` |

| From | To | What travels |
|---|---|---|
| WSL client `192.168.254.11` | `ise-1` `10.10.20.77`, UDP 1812 | RADIUS Access-Request (MAB), then Access-Accept or Access-Reject back |
| Windows laptop | DevNet sandbox network | Cisco Secure Client VPN, split-include tunnel |

---

<a id="s02"></a>
## 🧱 02 · Foundation: deployment, VPN address and test switch

![Section](https://img.shields.io/badge/Deployment%20%C2%B7%20Test%20Switch%20%C2%B7%20RADIUS%20Drop-0E8A6D?style=for-the-badge)

### 2.1 · The two-node deployment

**What it is.** ISE can run its roles on more than one node. Two nodes in one deployment give a primary and a secondary, so the policy service does not depend on a single server.

<p align="center">
  <img src="images/02-two-node-deployment.png" alt="ISE deployment nodes page" width="95%">
</p>
<p align="center"><em>Figure 02 · Deployment Nodes page: <code>ise-1</code> is PRI(A), PRI(M) and <code>ise-2</code> is SEC(A), SEC(M). Both run Administration, Monitoring, Policy Service and pxGrid, and both show a green node status.</em></p>

> This figure shows roles and health only. **Failover was not tested** in this lab.

### 2.2 · The address ISE will see

**What it is.** ISE only answers RADIUS clients it knows by IP address. The client reaches ISE through the VPN, so the VPN address is the one to register.

<p align="center">
  <img src="images/03-vpn-source-ip.png" alt="Cisco Secure Client statistics" width="95%">
</p>
<p align="center"><em>Figure 03 · Cisco Secure Client statistics: state Connected, tunnel mode Split Include, Client (IPv4) <code>192.168.254.11</code>.</em></p>

### 2.3 · Registering the test switch

<p align="center">
  <img src="images/04-network-devices-wsl-test-switch.png" alt="Network device entry for WSL-Test-Switch" width="95%">
</p>
<p align="center"><em>Figure 04 · Final network device entry: name <code>WSL-Test-Switch</code>, IP <code>192.168.254.11</code> with mask 32, device profile Cisco, RADIUS authentication settings ticked. The shared secret is set in ISE and is deliberately not shown or published.</em></p>

### 2.4 · What a RADIUS drop looks like

The first request I sent got no reply. The network device entry had been saved with a mistyped IP address (I did not keep a screenshot of the wrong entry), so ISE did not recognise the sender. ISE logged exactly why.

<p align="center">
  <img src="images/05-radius-drop-unknown-device.png" alt="RADIUS drop details" width="95%">
</p>
<p align="center"><em>Figure 05 · Event 5405 "RADIUS Request dropped", failure reason 11007 "Could not locate Network Device or AAA Client", NAS IPv4 address <code>192.168.254.11</code>. The resolution text points to Administration, Network Resources, Network Devices. After I corrected the IP (Figure 04 shows the final entry) the next request got a reply.</em></p>

---

<a id="s03"></a>
## 📬 03 · The catch-all problem

![Section](https://img.shields.io/badge/Catch--All%20Rule%20%C2%B7%20Guest%20Accepted%20%C2%B7%20Baseline-2EA44F?style=for-the-badge)

**What it is.** ISE checks authorization rules from top to bottom and uses the first one that matches. The policy set had a rule called `Basic_Authenticated_Access` that matches any request that passed authentication. For MAB, "passed authentication" only means ISE found the MAC in its endpoint list.

> **Order of events, so nothing is hidden:** I created the new corporate rule (section 04) first and then tested the guest laptop while the catch-all rule was still enabled. The guest got in through the catch-all, not through the new rule. Figure 07 shows which rule matched.

### Before: the guest laptop is accepted

<p align="center">
  <img src="images/06-before-guest-accepted-terminal.png" alt="Terminal: guest laptop accepted" width="95%">
</p>
<p align="center"><em>Figure 06 · <b>Before.</b> Terminal: request for MAC <code>AA-BB-CC-00-00-02</code> (the guest laptop) with Service-Type Call-Check, answered with <code>Received Access-Accept</code>. The shared secret is read into a shell variable, so it never appears in the command.</em></p>

<p align="center">
  <img src="images/07-before-guest-accepted-details.png" alt="ISE details: guest accepted by catch-all rule" width="95%">
</p>
<p align="center"><em>Figure 07 · <b>Before.</b> ISE details for the same request: Identity Group <code>GuestEndpoints</code>, Authorization Policy <code>Default &gt;&gt; Basic_Authenticated_Access</code>, result PermitAccess. The Steps list shows "Authentication Passed" and ends with "Returned RADIUS Access-Accept".</em></p>

> The group did nothing yet. Any MAC that ISE knows passes this rule, whether it is a corporate laptop or a guest.

---

<a id="s04"></a>
## 🔎 04 · The new rule

![Section](https://img.shields.io/badge/New%20Rule%20%C2%B7%20Group%20Condition%20%C2%B7%20Disable%20Catch--All-8957E5?style=for-the-badge)

**What it is.** A rule named `Permit_Corporate_Laptops` placed at the very top of the Default policy set. Its condition is a saved library condition, `Corporate_Laptops_Group`, which checks that the endpoint identity group equals `Corporate_Laptops`. Its result is `PermitAccess`. The exact definition is in [`configs/ise-gui-configuration.md`](configs/ise-gui-configuration.md).

<p align="center">
  <img src="images/08-rule-permit-corporate-laptops.png" alt="Authorization policy with the new first rule" width="95%">
</p>
<p align="center"><em>Figure 08 · Authorization Policy (13), new rule highlighted at the top: condition <code>Corporate_Laptops_Group</code>, profile PermitAccess, enabled, hits 0 because nothing had used it yet.</em></p>

A new rule at the top is not enough, because the catch-all rule below it still matches every known MAC. So the catch-all was switched off. It was disabled, not deleted, so it can be turned back on.

<p align="center">
  <img src="images/09-catch-all-rule-disabled.png" alt="Catch-all rule disabled" width="95%">
</p>
<p align="center"><em>Figure 09 · Bottom of the policy list: <code>Basic_Authenticated_Access</code> (condition <code>Network_Access_Authentication_Passed</code>) shows a grey disabled status, and <code>Default</code> stays enabled with result DenyAccess. The Hits column reads 3 for the catch-all and 2 for <code>Default</code>; the 2 matches the two DenyAccess rows in Figure 16.</em></p>

---

<a id="s05"></a>
## 🛡️ 05 · Proof: accepted and rejected

![Section](https://img.shields.io/badge/Accept%20%C2%B7%20Reject%20%C2%B7%20Authorization%20Steps-D73A49?style=for-the-badge)

| Request | Group | Matched rule | Result | Figures |
|---|---|---|---|---|
| Guest `...02`, catch-all enabled | GuestEndpoints | `Basic_Authenticated_Access` | Access-Accept | 06, 07 |
| Corporate `...01`, new rule in place | Corporate_Laptops | `Permit_Corporate_Laptops` | Access-Accept | 10 |
| Guest `...02`, catch-all disabled | GuestEndpoints | `Default` | Access-Reject | 11, 12 |
| Corporate `...01` moved to guest group | GuestEndpoints | `Default` | Access-Reject | 13, 14, 15 |

### The corporate laptop matches the new rule

<p align="center">
  <img src="images/10-corporate-accepted-details.png" alt="ISE details: corporate laptop accepted by new rule" width="95%">
</p>
<p align="center"><em>Figure 10 · Request for <code>AA:BB:CC:00:00:01</code>: Identity Group <code>Corporate_Laptops</code>, Authorization Policy <code>Default &gt;&gt; Permit_Corporate_Laptops</code>, result PermitAccess, network device <code>WSL-Test-Switch</code>. Captured before the catch-all was disabled, so the specific rule won because it sits higher in the list.</em></p>

### After: the guest laptop is rejected, the corporate laptop still gets in

<p align="center">
  <img src="images/11-after-both-laptops-terminal.png" alt="Terminal: guest rejected, corporate accepted" width="95%">
</p>
<p align="center"><em>Figure 11 · <b>After.</b> Terminal with the catch-all disabled: the guest request (<code>...02</code>) gets <code>Received Access-Reject</code> and the corporate request (<code>...01</code>) gets <code>Received Access-Accept</code>. The line "Expected Access-Accept got Access-Reject" is radclient's own wording, not an error.</em></p>

<p align="center">
  <img src="images/12-guest-denied-details.png" alt="ISE details: guest denied by Default rule" width="95%">
</p>
<p align="center"><em>Figure 12 · <b>After.</b> ISE details for the guest request: event 5400 "Authentication failed", Authorization Policy <code>Default &gt;&gt; Default</code>, result DenyAccess, failure reason 15039 "Rejected per authorization profile". The Steps list shows "Authentication Passed" first and the rejection second.</em></p>

> **The tricky idea:** in MAB, "Authentication Passed" only means ISE found the MAC. The decision to reject comes later, from the authorization rule. That is why a red entry can still contain the step "Authentication Passed".

---

<a id="s06"></a>
## 🌐 06 · One group change flips the result

![Section](https://img.shields.io/badge/Move%20the%20MAC%20%C2%B7%20Same%20Request%20%C2%B7%20New%20Result-F08C00?style=for-the-badge)

**What it is.** The strongest test of "the group controls access": take the corporate laptop that was accepted, change only its group to `GuestEndpoints`, and send the identical request again.

<p align="center">
  <img src="images/13-move-laptop-to-guest-group.png" alt="Edit Endpoint window with GuestEndpoints selected" width="95%">
</p>
<p align="center"><em>Figure 13 · Edit Endpoint window for <code>AA:BB:CC:00:00:01</code> with Static Group Assignment ticked and Identity Group Assignment set to <code>GuestEndpoints</code>, captured before clicking Save. The description still says "Test corporate laptop"; I left it unchanged.</em></p>

<p align="center">
  <img src="images/14-moved-laptop-rejected-terminal.png" alt="Terminal: moved laptop rejected" width="95%">
</p>
<p align="center"><em>Figure 14 · The identical request for <code>AA-BB-CC-00-00-01</code> now gets <code>Received Access-Reject</code>. Only the group changed.</em></p>

<p align="center">
  <img src="images/15-moved-laptop-denied-details.png" alt="ISE details: moved laptop denied" width="95%">
</p>
<p align="center"><em>Figure 15 · ISE details for that request: Identity Group <code>GuestEndpoints</code>, Authorization Policy <code>Default &gt;&gt; Default</code>, result DenyAccess, failure reason 15039.</em></p>

### The whole story in Live Logs

<p align="center">
  <img src="images/16-live-logs-overview.png" alt="ISE Live Logs overview" width="95%">
</p>
<p align="center"><em>Figure 16 · Live Logs with the Identity Group and Authorization Profile columns. Reading from the bottom: the early drop, then PermitAccess for both groups, then DenyAccess for <code>GuestEndpoints</code> from the 15:32 UTC request onwards. The blue rows are ISE's repeat summaries. ISE shows UTC, and South Africa is UTC+2.</em></p>

### Final state of the test endpoints

<p align="center">
  <img src="images/17-test-endpoints-final-state.png" alt="Endpoints list in final state" width="95%">
</p>
<p align="center"><em>Figure 17 · Context Visibility, Endpoints: both test MACs (<code>aabbcc000001</code> and <code>aabbcc000002</code>) show MAB as the authentication policy, <code>Default</code> as the authorization policy and failure reason "15039 Rejected per authorization profile", because <code>...01</code> was moved to the guest group in the last test. The first two rows (<code>employee10</code> and <code>ScaleUser1</code>) were already in the sandbox before I created any test endpoints.</em></p>

---

<a id="s07"></a>
## 🧰 07 · Troubleshooting matrix

![Section](https://img.shields.io/badge/Symptoms%20%C2%B7%20Causes%20%C2%B7%20Evidence-57606A?style=for-the-badge)

| Symptom | Likely cause | How it was tested | Result | Evidence |
|---|---|---|---|---|
| `radclient` prints "No reply from server" | ISE drops RADIUS from an IP it does not know; the device entry held a mistyped IP | Checked the RADIUS Drops counter in Live Logs and opened the drop details | Event 5405, failure 11007, NAS IP `192.168.254.11`; after correcting the entry the request got a reply | Fig 04, 05 |
| Guest laptop is accepted | Catch-all rule `Basic_Authenticated_Access` matches any known MAC | Opened the ISE details of the accepted request | Authorization Policy was the catch-all, Identity Group `GuestEndpoints` | Fig 06, 07 |
| Guest still accepted although the new corporate rule exists | The catch-all rule sits below the new rule and still matches | Compared the accepted request with the policy list | Catch-all disabled; guest then rejected | Fig 08, 09, 11, 12 |
| Red entry contains "Authentication Passed" | MAB authentication only looks up the MAC; the reject comes from authorization | Read the Steps list of the red entry | Step 15039 "Rejected per authorization profile" after step 22037 | Fig 12, 15 |
| Corporate laptop should now be blocked | It was moved to the guest group, so no rule permits it | Changed only the group and repeated the request | Access-Reject, Default rule, DenyAccess | Fig 13, 14, 15 |

---

<a id="s08"></a>
## 📝 08 · Design decisions and notes

![Section](https://img.shields.io/badge/Design%20%C2%B7%20Limits%20%C2%B7%20Next%20Steps-0969DA?style=for-the-badge)

**Design decisions**

- **A test client instead of a switch.** The sandbox contains ISE but no switch. A RADIUS request with `Service-Type = Call-Check` and the MAC in `Calling-Station-Id` is what a switch sends for MAB, so ISE evaluates it the same way.
- **The new rule goes first.** ISE uses the first matching rule, so a specific permit rule must sit above any broad rule.
- **Disable the catch-all, do not delete it.** It is easy to switch back on, and the `Default` rule at the bottom (DenyAccess) then catches everything that no rule permits.
- **Static group assignment for the test endpoints.** It makes the lab repeatable: the group is set by hand, so the result depends only on the policy.
- **The shared secret is not published.** It was read into a shell variable with `read -s`, so it is not in any command or screenshot.

**Limits of this lab, said plainly**

- **MAB is weak on its own.** A MAC address can be copied. A device that fakes a corporate MAC would be treated as a corporate laptop. 802.1X with certificates is the stronger next step.
- **No 802.1X and no TrustSec.** The Security Groups column of the new rule is empty, so this is not micro-segmentation.
- **No failover test.** Figure 02 shows roles and health only.
- **No physical switch.** The requests come from a Linux test client.
- **No screenshot opens the saved condition itself.** Figure 08 shows the rule using it and Figures 10 and 12 show what it does. The definition is written in the config file.
- **The ISE version is not claimed,** because none of the figures shows it.

**Notes on the sandbox**

- ISE shows times in UTC. South Africa is UTC+2, so 15:09 in ISE is 17:09 local time.
- The sandbox runs ISE in evaluation mode (47 days left at the time of the lab), and the reservation is temporary.
- The sandbox already contained a network device named `pez_simulator` and two endpoints, `employee10` and `ScaleUser1`. I did not create or change them.
- Closing the Conditions Studio window with the X discards a condition that has not been applied, and the apply button sits at the bottom of the window, out of view on a small screen. Zoom the browser out first.

**Where this fits.** Network access control sits in the same family as port-level access control and zero-trust style access decisions (for example NIST SP 800-207). This lab covers one small piece of that, MAB with an authorization rule.

---

<a id="repo"></a>
## 📂 Repository structure

```text
cisco-ise-mab-network-access-control/
├── README.md
├── configs/
│   ├── ise-gui-configuration.md
│   └── wsl-test-client.sh
└── images/
    ├── 01-topology.png
    ├── 02-two-node-deployment.png
    ├── 03-vpn-source-ip.png
    ├── 04-network-devices-wsl-test-switch.png
    ├── 05-radius-drop-unknown-device.png
    ├── 06-before-guest-accepted-terminal.png
    ├── 07-before-guest-accepted-details.png
    ├── 08-rule-permit-corporate-laptops.png
    ├── 09-catch-all-rule-disabled.png
    ├── 10-corporate-accepted-details.png
    ├── 11-after-both-laptops-terminal.png
    ├── 12-guest-denied-details.png
    ├── 13-move-laptop-to-guest-group.png
    ├── 14-moved-laptop-rejected-terminal.png
    ├── 15-moved-laptop-denied-details.png
    ├── 16-live-logs-overview.png
    └── 17-test-endpoints-final-state.png
```

---

<div align="center">

**Built and documented by [@mlungisi707](https://github.com/mlungisi707)**

<img src="https://capsule-render.vercel.app/api?type=waving&color=0:2c5364,50:203a43,100:0f2027&height=120&section=footer" width="100%" alt="footer banner"/>

</div>
