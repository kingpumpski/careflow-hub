# Insurer-paid withholding-tax certificate accounting

## Business event

An insurance company withholds tax from a facility's approved claim settlement and pays that tax directly to the Ghana Revenue Authority on the facility's behalf. The insurer shares the tax certificate with the facility. This is not a cash receipt by the facility.

## Posting when the certificate is received

For a certificate-backed amount, CareFlow records:

| Account | Debit (GH¢) | Credit (GH¢) |
|---|---:|---:|
| Withholding Tax Receivable (tax-credit asset) | Certificate amount | — |
| Accounts Receivable — Insurance Company | — | Certificate amount |

This recognises the recoverable tax credit and reduces the insurer's outstanding receivable. It does not debit Bank/Cash and does not recognise a second expense.

The certificate record is linked to a monthly claims settlement period and stores the insurer, certificate reference, certificate date, date received, amount and notes. The server validates that the period has confirmed actual WHT and that the cumulative certificate amount does not exceed that confirmed amount. Multiple partial certificates are allowed; duplicate references are rejected.

## Provisional estimate accounting

A provisional WHT estimate is calculated on the submitted gross amount using the facility-approved rate. It is retained in the withholding-tax and monthly-submission records for reconciliation and comparison with the insurer's advice.

**New monthly submissions do not create a general-ledger WHT Expense / WHT Payable journal.** The estimate is not a recognized expense, liability, cash receipt or tax-credit receivable. The submitted claim still creates its normal Accounts Receivable / Claims Revenue journal.

Historical submissions may contain the earlier provisional WHT Expense / WHT Payable journal. When the first valid certificate is recorded for such a legacy period, the receipt workflow reverses that historical journal once. It does not create a reversal for new estimate-only submissions, because no provisional journal exists for them.

The actual certificate amount—not the provisional estimate or advice-only amount—becomes the recognized WHT tax-credit asset.

## Statement and claims schedule

- The company Statement of Account contains only the selected insurer's Accounts Receivable ledger transactions for the requested dates, including opening balance and every fetched transaction. It no longer contains the separate Claims & WHT Reconciliation panel.
- A certificate-backed WHT transaction appears as a distinct credit line in the insurer's statement and contributes to the closing and later brought-forward balance.
- The Claims Schedule shows Claims Period, Submitted, Rejected, Payments, confirmed Withholding Tax, Outstanding and Rejection Rate. Outstanding is Submitted (excluding rejected claims) less cash payments less confirmed actual WHT. Provisional estimates do not reduce outstanding.

## Release controls

The receipt table and RPC are additive migrations and are tested in the disposable PostgreSQL workflow. The UI uses the `VITE_CAREFLOW_WHT_CERTIFICATE_RECEIPTS_ENABLED` release switch. Keep it disabled until the migration-history reconciliation and production release gates are complete. Do not force-apply or mark old migrations applied to enable this feature.


## Implementation update — 2026-12-01

- PR #205 removes provisional WHT Expense / WHT Payable journals from new monthly claim submissions while preserving the provisional rate and amount for reconciliation.
- PR #204 separates provisional estimates, advice-confirmed amounts awaiting certificates, and certificate-backed tax-credit receivables in the WHT report.
- PR #206 keeps the Income Statement memo populated from reconciliation data rather than historical WHT Expense journals.
- PR #207 adds a disposable PostgreSQL behavior test for submission, idempotent retry, duplicate-period protection, payment advice and certificate receipt. Its validation must pass before merge.

These repository changes do not constitute a production release. Certificate capture remains gated until the production migration history, restored-copy rehearsal and explicit release approval are complete.