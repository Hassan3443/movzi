# What a driver must do to close a delivery

A delivery is closed by proof of delivery. Five things are checked, and the
server refuses the proof if a required one is missing: the receiver's code, at
least one delivery photo, at least one pickup condition photo, a signature, and
a location inside the dropoff zone.

The rule that governs all of them: **a device fault must never stop a delivery
from being completed, and it must never be hidden either.** A driver standing at
a customer's door with their goods has to be able to close the job with the phone
in his hand, whatever is broken on it. What he cannot do is close it silently
without the evidence - so anything waived is recorded on the job, in the driver's
own words, and the office and the customer can see that the delivery was closed
without that evidence rather than that the evidence was never asked for.

That gives three classes of check:

| Class | Checks | What happens when it fails |
| --- | --- | --- |
| Required, no waiver | Receiver code, signature | The job cannot be closed. These need nothing from the device but the screen, so a failure here is a fault in the app, not in the driver's phone. |
| Waivable with a confirmation | Delivery photo, pickup condition photo, location fix | The driver is told what is missing, what it costs him (no evidence if the customer disputes the load, no protection if the address is wrong), and can close the job anyway by confirming. The job records `waived: photos` / `waived: condition` / `waived: location` with a timestamp and the reason the app observed - camera unavailable, permission denied, no fix. |
| Warning only | Being outside the geofence by a small margin, a slow fix, a late condition capture | Shown, recorded, not blocking. |

Two rules follow from that and apply to every screen that asks for a photo:

1. **Every photo a driver must provide is reachable two ways, each with its own
   tap: the camera and the gallery.** They cannot be chained behind one button,
   because a second picker started after an `await` has lost the user gesture
   that lets it open, and fails silently. A driver whose camera is denied or held
   by another app must still be able to finish.
2. **Every check is shown before it can fail.** The driver learns what the job
   needs when the flow opens and while he is still driving, not after he has
   collected the code, photographed the goods and asked the customer to sign.
   Submitting is the backstop, never the first time he hears it.

An error that names a fix carries the control that applies it: a location error
offers the button that opens location settings, not only the instruction.
