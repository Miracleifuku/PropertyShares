# PropertyShares - Real Estate Tokenization Platform

## Overview

**PropertyShares** is a simplified blockchain-based platform for tokenizing real estate assets. It allows property owners to tokenize assets into fractional ownership tokens, enabling investors to participate in real estate projects with flexible investments. The platform supports investment tracking, yield distribution, and secure token transfers.

## Features

* Property tokenization with detailed metadata (name, location, value, tokens, minimum investment)
* Investor participation through fractional token ownership
* Platform fee handling on investments
* Yield distribution by property owners to token holders
* Secure yield claiming by investors
* Token transfers between investors
* Property lifecycle management (active/inactive)
* Administrative controls for pausing/resuming contract and updating fees

## Data Structures

* **properties** – Stores property details and investment configuration
* **token-ownership** – Tracks user token balances per property
* **user-investments** – Records user investments and ownership history
* **yield-distributions** – Defines yield payouts for property owners
* **user-yield-claims** – Tracks user yield claims for transparency

## Read-Only Functions

* `get-property(property-id)` – Fetch property details
* `get-user-tokens(property-id, user)` – Get user’s token balance for a property
* `get-user-investment(user, property-id)` – Fetch investment record
* `can-invest(property-id, amount)` – Check investment eligibility
* `calculate-investment-cost(property-id, tokens)` – Calculate cost of tokens
* `get-investment-progress(property-id)` – Track funding progress
* `get-yield-distribution(property-id, distribution-id)` – Fetch yield details
* `has-claimed-yield(user, property-id, distribution-id)` – Check if yield claimed
* `calculate-user-yield(user, property-id, distribution-id)` – Compute user entitlement
* `get-total-properties()` – Get total registered properties

## Public Functions

### Property Management

* `add-property(name, location, total-value, total-tokens, minimum-investment)` – Add a new property (owner only)
* `update-property-status(property-id, is-active)` – Activate/deactivate property

### Investment & Ownership

* `invest-in-property(property-id, amount)` – Invest in a property by purchasing tokens
* `transfer-tokens(property-id, recipient, tokens)` – Transfer ownership tokens

### Yield Management

* `distribute-yield(property-id, distribution-id, total-amount)` – Distribute yields to token holders (property owner only)
* `claim-yield(property-id, distribution-id)` – Claim allocated yield

### Administration

* `pause-contract()` – Pause all contract activity (owner only)
* `resume-contract()` – Resume contract activity (owner only)
* `update-platform-fee(new-fee-percentage)` – Update platform fee (max 10%)

## Error Codes

* `ERR_UNAUTHORIZED (401)` – Unauthorized access
* `ERR_NOT_FOUND (404)` – Record not found
* `ERR_ALREADY_EXISTS (409)` – Record already exists
* `ERR_INSUFFICIENT_FUNDS (402)` – Insufficient tokens/funds
* `ERR_INVALID_AMOUNT (400)` – Invalid amount provided
* `ERR_PROPERTY_NOT_ACTIVE (403)` – Property inactive or contract paused
* `ERR_INVALID_PERCENTAGE (405)` – Invalid platform fee percentage
* `ERR_PROPERTY_SOLD_OUT (406)` – All tokens sold
* `ERR_MINIMUM_INVESTMENT (407)` – Below minimum investment

## Financial Parameters

* **Platform Fee:** Default 2.5% (adjustable up to 10%)
* **Minimum Investment:** Set per property
* **Price per Token:** Determined by `total-value / total-tokens`
