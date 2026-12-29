# Blue Striker code redemption

The main menu now has a code screen and a mailbox. The demonstration code is
`BLUESTRIKER-TESTE`. It grants a Pulse Rifle skin entry to the local profile's
mailbox; receiving the mail moves the item ID into the local inventory.

This is a client-side prototype for checking the flow. Codes, redeemed state,
mail and inventory are stored in `user://profile.save`, so editing the save or
the game can bypass the code. Do not sell or distribute valuable codes with
this version. A public shop needs a server endpoint that validates each code,
ties redemption to an account, and records one-time use before the game adds
the item to the mailbox.

The current weapon list has a Pulse Rifle and no AK. The sample reward is
therefore a Pulse Rifle item entry. Applying weapon skins during matches is a
separate game feature and is not implemented in this prototype.
