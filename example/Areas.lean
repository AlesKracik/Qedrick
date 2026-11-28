import Areas.Auth
import Areas.Account
import Areas.Subscription
import Areas.Reservation

/-- Every area the checker runs. -/
def Areas.all : List Spec.Entry := [Auth.entry, Account.entry, Subscription.entry, Reservation.entry]
