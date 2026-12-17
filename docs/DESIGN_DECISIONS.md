# Mobile design decisions

- A driver who reaches delivery without a condition record sees the photo task first. A late photo documents current condition only. The device may queue it before proof when connectivity drops.
- Route previews join the supplied coordinates or zone centres. They are labelled approximate because there is no road routing endpoint. Actual GPS samples appear separately in lime. Overlapping stops share a coordinate with offset symbols.
- Street text uses first-strong direction isolation so a leading building number stays with a Latin or Arabic address.
- Shipper Wallet lists completed trip charges and payment methods. The product has no customer stored balance. The driver's balance always comes from the wallet response. A settlement check records an earlier credit without counting it twice. Cash receipts, debts and commission repayments are labelled separately.

- Driver startup requests active states through the existing jobs filter before mounting offers or wallet. A page full of newer offers must not hide an assigned trip. Shipper home checks for older live jobs when recent history fills the first page.
- A connection notice follows failed HTTP requests and timeouts. Retry checks the existing zones endpoint without replaying a booking or a payment. Queued evidence uses the separate driver sync flow.
- Wallet periods begin at Cairo midnight so a job completed after midnight belongs to the day the driver expects. The ledger opens first and the trip selector keeps a long list of earnings from pushing recent debits off screen.
- Arabic type uses bundled Tajawal with Western digits for prices, addresses, times and codes. The route uses a word between stops because an arrow was missing in the bundled font during preview.
- The SDK Material export and locale delegates stay compatible with the declared minimum Flutter version. The split Material and Cupertino packages are unavailable there. Only these deprecated references have local exceptions.
- The delivery problem dialog explains that it does not send a report. No report submission was added to the API.
