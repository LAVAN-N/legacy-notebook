# Dashboard Analytics & Profit Tracking Specification

## 1. Purpose & Context

The current main screen functions as an **Operational Home Page** for daily field execution (starting today's route, quick actions, and viewing recent activity). It does not yet serve as an analytical **Dashboard** where the business owner can filter, sort, visualize, and audit financial performance.

This specification defines the **Owner Analytics Dashboard**—a dedicated analytical view (or mode) built around three core questions:
1. **What is the total money owed to the business, and how is it moving?**
2. **Where are dues concentrated, and how effectively are they being collected across routes?**
3. **Which products are selling, what is their margin, and how much profit has actually been realized in cash?**

---

## 2. Core Analytical Components

### 2.1 Total Due Tracker (Single Top Component)
A single high-clarity summary component pinned at the top of the Dashboard.

- **Primary Metric — Total Business Due:** Net outstanding balance across all active customers, following the domain formula (total financed amount minus total `PAYMENT` and `PARTIAL_PAYMENT` collections). `CARRY_FORWARD` visits never reduce this figure.
- **Movement Indicators (within selected timeframe):**
  - **Added by Sales (+):** Total new credit/financed amount added during the selected period.
  - **Reduced by Collections (−):** Total cash collected via `PAYMENT` and `PARTIAL_PAYMENT` during the selected period.
  - **Net Change:** Whether total due grew or shrank over the period, giving an immediate pulse on cashflow health.

---

### 2.2 Due & Collection Filter (Route Performance)
A filterable, sortable breakdown of dues and collection efficiency across the route hierarchy.

- **Hierarchy & Drill-Down Dimensions:**
  - **By Weekday** (Monday through Sunday)
  - **By Place** (Villages / Towns within a weekday)
  - **By Area** (Streets / Zones within a place)
- **Metrics Shown per Row / Segment:**
  - **Outstanding Due (`₹`):** Remaining uncollected balance for that segment.
  - **Collected Amount (`₹`):** Total collected in the selected date window.
  - **Collection Rate (`%`):** Ratio of collected amount against expected/collectible due for that segment.
  - **Client Coverage:** Total clients vs. visited/pending clients.
- **Controls:**
  - **Timeframe Filter:** Today, This Week, This Month, or Custom Date Range.
  - **Scope Filter:** Filter by specific Weekday, Place, or Area.
  - **Sort Options:** Highest Due, Lowest Collection Rate (highlights lagging routes), Highest Collected, or Route Order.

---

### 2.3 Sale, Margin & Realized Profit Filter
A product-and-client sales analysis view connecting **inventory cost**, **sale price**, and **customer collections** to track true business profit.

#### Business Rule: When Profit Is Realized
- In a **Ready Sale**, full payment is received immediately—investment (cost) is recovered and profit is **realized at the moment of sale**.
- In a **Credit Sale**, the customer pays an advance and carries the remaining balance in their single unified running account.
- **Profit comes only when the credit sale closes completely:** Until the financed balance covering that sale is fully collected, the business is still recovering its cost/investment. Margin on an open credit sale is tracked as **Unrealized / Pending Margin**. Once the sale is completely settled through collections, the investment is recovered and the margin converts to **Realized Profit**.
- **Compatibility with One Running Balance:** Because customers maintain one unified running balance (never per-product EMIs), collections settle open credit sales chronologically (**FIFO — oldest open sale first**), or via explicit item/sale allocations where recorded, so every rupee collected accurately drives sale closure and profit realization without breaking the single-balance rule.

#### Metrics Shown per Sale / Product Slice
- **Product & Quantity Sold** (with Category and Brand tags)
- **Cost (Investment):** Historical unit cost × quantity at the time of sale.
- **Sale Value:** Final billed amount (including any credit charge or discount).
- **Gross Margin (`₹` and `%`):** Sale Value minus Cost.
- **Client Collection Progress:** How much has been recovered toward closing that sale (`Paid / Total` and `%`), honoring the client's running balance.
- **Profit Status:**
  - **Realized Profit:** Sale is completely closed (`0` remaining balance on that sale).
  - **Recovering Investment:** Sale is still open; shows how much of the cost is still unrecovered vs. pending margin.

#### Controls
- **Filters:** Date Range, Product, Category, Brand, Customer, Sale Type (`READY` / `CREDIT`), and Profit Status (`All`, `Profit Realized`, `Open / Recovering`).
- **Sort Options:** Highest Realized Profit, Highest Margin `%`, Highest Pending Recovery, Most Units Sold, or Most Recent.
- **Summary Totals:** Aggregate Investment (Cost), Total Billed Sales, Unrealized Margin, and Realized Profit for the active filter selection.

---

## 3. Data Tracking & Storage Requirements

To ensure historical accuracy and fast offline-first dashboard queries, the following facts must be tracked and persisted in both the local store and cloud database:

1. **Cost Snapshot at Time of Sale:**
   - Each sold line item must permanently record the product's **unit cost price as of the sale date**. Updating a product's cost price in Inventory later must never retroactively alter margins or profits of past sales.
2. **Complete Sale Pricing Breakdown:**
   - Discounts, credit charges (`%` or `₹` and amount), and applied customer wallet credit must remain stored separately from free-text remarks so net revenue and margin calculations remain exact.
3. **Chronological Settlement / Closure State:**
   - The system must be able to derive (or maintain) how much of each credit sale has been recovered from the customer's running balance collections—using chronological FIFO order across a customer's financed sales (plus any explicit collection allocations)—so each sale reliably knows whether it is **Open** or **Closed (Profit Realized)**.
4. **Offline-First Parity:**
   - All tracking fields must be captured locally during offline sales/collections, queued cleanly for sync, and mirrored in cloud views/queries so the Dashboard works identically with or without network connectivity.

---

## 4. Phased Rollout Plan

### Phase 1 — Data Tracking Foundation
- Capture and persist the **cost-price snapshot** on every sold line item at sale creation (both locally and in the cloud), and backfill historical sold items from current product cost where missing.
- Ensure discounts, credit charges, and settlement/closure timestamps are cleanly persisted and synced offline-first.

### Phase 2 — Total Due Tracker & Route Due/Collection Analysis
- Separate or promote the **Operational Home** vs. **Analytics Dashboard** entry points cleanly.
- Roll out the single top **Total Due** component showing net balance, period sales additions, and period collection reductions.
- Roll out the **Due & Collection Filter** with Weekday → Place → Area drill-down, timeframe selector, collection rate `%`, and sorting.

### Phase 3 — Product Sales, Margin & Realized Profit View
- Roll out the **Sale Filter** mapping sold products to their cost snapshot, margin (`₹` and `%`), and client running-balance closure status.
- Surface **Realized Profit** (closed sales) separately from **Unrealized / Pending Margin** (open credit sales) with product, category, brand, client, and status filters.

### Phase 4 — Visualizations, Trends & Verification
- Add clean visual charts (due vs. collection trend, route comparison bars, and realized vs. pending profit split) adhering to the editorial design system and outdoor-contrast standards.
- Verify math accuracy across Ready sales, Credit sales, Partial Payments, Carry-Forwards (must never reduce due), Product Returns, and Undo flows in both offline and online modes.
