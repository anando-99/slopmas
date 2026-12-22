# KPI pool. id, tier, text ({n} = target), spec
K = []
def k(id, tier, text, **spec):
    K.append((id, tier, text, spec))

DAYS = [2, 3, 3, 4, 4]

# ---- easy
k("ship_2", "easy", "Ship {n} presents", ev="accepted", n=[2, 3, 3, 4, 4])
k("tape_3", "easy", "Tape {n} things down", ev="taped", n=3)
k("glue_2", "easy", "Glue {n} things together", ev="glued", n=2)
k("click_4", "easy", "Click {n} parts into place", ev="clicked", n=[4, 5, 6, 6, 6])
k("cocoa_1", "easy", "Drink some cocoa", ev="cocoa", n=1)
k("lift_15", "easy", "Lift {n} things", ev="lifted", n=15)
k("throw_3", "easy", "Throw {n} things (gently)", ev="threw", n=3)
k("stamp_2", "easy", "Stamp {n} presents", ev="stamped", n=2)
k("paper_2", "easy", "Pull {n} sheets of wrapping paper", ev="paper", n=2)
k("wind_2", "easy", "Wind up {n} toys", ev="wound", n=2)
k("popup_1", "easy", "Close an HR window (the X is a lie)", ev="popup_closed", n=1, supply="popup")
k("no_fall_60", "easy", "Go 60 seconds without falling over", kind="calm", ev="bananaslip", secs=60, group="fall")
k("jack_hop", "easy", "Make a jack-in-the-box jump", ev="hopped", n=1, toy="jack")
k("ship_train", "easy", "Ship a train", ev="accepted", n=1, ship="train", toy="train")
k("ship_jack", "easy", "Ship a jack-in-the-box", ev="accepted", n=1, ship="jack", toy="jack")

# ---- tricky
k("ship_early", "tricky", "Ship a present within 90 seconds of clocking in", ev="accepted", n=1, early=90)
k("book_1", "tricky", "Ship a BOOK-grade present", ev="accepted", n=1, flag={"book": True})
k("book_2", "tricky", "Ship {n} BOOK-grade presents", ev="accepted", n=2, flag={"book": True}, day=1)
k("streak_3", "tricky", "Ship {n} in a row without a rejection", kind="streak", ev="accepted", reset=["rejected"], n=3)
k("combo_5", "tricky", "Reach a x{n} combo", kind="combo", n=5)
k("combo_8", "tricky", "Reach SIGMA (x{n} combo)", kind="combo", n=8, day=1)
k("quota_fast", "tricky", "Hit the quota with time to spare", kind="quota", secs=[60, 90, 90, 90, 90])
k("two_kinds", "tricky", "Ship {n} different kinds of toy", kind="distinct", ev="accepted", key="toy", n=2)
k("three_kinds", "tricky", "Ship {n} different kinds of toy", kind="distinct", ev="accepted", key="toy", n=3, day=2)
k("memo_ship", "tricky", "Ship a present while a memo is in force", ev="accepted", n=1, memo=True)
k("last_call", "tricky", "Ship a present after Last Call", ev="accepted", n=1, late=True)
k("snatch_1", "tricky", "Take a part out of Kevin's hands", ev="snatched", n=1)
k("kevin_banana", "tricky", "Make Kevin slip on a banana", ev="kevin_slipped", n=1, day=1, supply="banana")
k("send_off", "tricky", "Send a visitor packing", ev=["krampus_beaten", "humbug_beaten", "cat_beaten", "mari_beaten"], n=1, needs="villain_any")
k("hit_visitor", "tricky", "Hit a visitor with something", ev=["krampus_hit", "humbug_hit", "cat_hit"], n=1, needs="villain_any")
k("end_clean", "tricky", "Close the day with no thefts", kind="end", stat="stolen", max=0)
k("end_tidy", "tricky", "Feed the Grinder fewer than {n} parts", kind="end", stat="wasted", max=5, n=6)
k("wrapped_nice", "tricky", "Ship a present wrapped to 80% or better", ev="accepted", n=1, min={"wrapped": 80})
k("rocket_up", "tricky", "Launch a rocket", ev="launched", n=1, toy="rocket")
k("ship_bear", "tricky", "Ship a bear", ev="accepted", n=1, ship="bear", toy="bear")
k("ship_rocket", "tricky", "Ship a rocket", ev="accepted", n=1, ship="rocket", toy="rocket")
k("ship_goose", "tricky", "Ship a goose", ev="accepted", n=1, ship="goose", toy="goose")

# ---- silly
k("glued_3", "silly", "Ship something glued in three places", ev="accepted", n=1, min={"glued": 3})
k("buzzing", "silly", "Ship a present while buzzing on cocoa", ev="accepted", n=1, buzz=True)
k("goose_honk", "silly", "Make a goose honk", ev="honked", n=1, toy="goose")
k("bear_dance", "silly", "Make a bear dance", ev="danced", n=1, toy="bear")
k("hit_fish", "silly", "Hit Kevin with a fish", ev="bonked", n=1, hit_with="fish", supply="fish")
k("hit_pipe", "silly", "Bonk Kevin with a metal pipe", ev="bonked", n=1, hit_with="pipe", supply="pipe")
k("hit_toilet", "silly", "Bonk Kevin with a tiny toilet", ev="bonked", n=1, hit_with="toilet", supply="toilet")
k("lift_chicken", "silly", "Lift a rubber chicken", ev="lifted", n=1, part="chicken", supply="chicken")
k("button_1", "silly", "Press the red button (it says not to)", ev="pressed", n=1)
k("fish_3", "silly", "Make the fish sing {n} times", ev="fish", n=3)
k("cocoa_3", "silly", "Drink {n} cups of cocoa", ev="cocoa", n=3)
k("fall_once", "silly", "Fall over, on purpose", ev="bananaslip", n=1, supply="banana", group="fall")
k("sentence", "silly", "Let a present finish its sentence", ev="bubble_done", n=1)
k("win_rhyme", "silly", "Win a rhyme", ev="mari_good", n=1, needs="villain_all")
k("hit_krampus", "silly", "Hit Krampus", ev="krampus_hit", n=1, needs="villain_all")
k("tape_5", "silly", "Ship something with {n} pieces of tape on it", ev="accepted", n=1, min={"tapes": 5})
k("pen_use", "silly", "Ship something wrong and let the Lucky Pen fix it", ev="pen_used", n=1, tool="pen")
k("slipper_use", "silly", "Step on a banana in the slippers", ev="slipper_saved", n=1, tool="slippers", supply="banana")
k("bell_ring", "silly", "Hear Kevin's bell", ev="bell_rung", n=1, tool="bell")
k("intern_fetch", "silly", "Let the intern bring you a part", ev="intern_fetched", n=1, tool="intern")
k("tray_take", "silly", "Take a spare part from the tray", ev="tray_taken", n=1, tool="tray")
k("knock_wait", "silly", "Be warned by the Please Knock sign", ev="knocked", n=1, tool="knock", needs="villain_any")

DONE = ["Stamped. HR is moved. HR is rarely moved.", "Target met. We are as surprised as you.", "KPI achieved. Your file has been updated, loudly.",
        "That one counts. Do not make it a habit.", "Done. Gretchen has made a small noise.", "Noted, filed and mildly celebrated.",
        "Excellent. We will raise the bar when you are not looking.", "A tick. Framed. By nobody."]
BONUS = ["Full slip. HR has run out of forms to be impressed on.", "All three. We are legally required to call this 'engaged'.",
         "Three for three. The slip has been stamped with real ink.", "A perfect slip. Do not tell Kevin. He will want one."]
