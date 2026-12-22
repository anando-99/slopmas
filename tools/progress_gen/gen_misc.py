# milestones, collection, ranks, ui strings
# id, kind, key, n, reward aura, name, text
MS = [
 ("first_ship", "stat", "shipped", 1, 200, "First Present Out", "You shipped something and it was accepted. Kevin has been told."),
 ("ship_10", "stat", "shipped", 10, 500, "Ten Presents", "Ten accepted presents. A small hat was considered."),
 ("ship_50", "stat", "shipped", 50, 1500, "Fifty Presents", "Fifty. HR has stopped counting out loud."),
 ("ship_200", "stat", "shipped", 200, 4000, "Two Hundred Presents", "Two hundred. A child somewhere is mildly happy."),
 ("books_5", "stat", "books", 5, 800, "Five By The Book", "Five BOOK-grade presents. Gretchen has a new face for you."),
 ("books_25", "stat", "books", 25, 2500, "A Library", "Twenty-five by the book. You are the book."),
 ("fall_5", "stat", "falls", 5, 300, "Gravity Enthusiast", "You have fallen over five times. Gravity thanks you."),
 ("fall_25", "stat", "falls", 25, 1000, "Gravity's Favourite", "Twenty-five falls. The floor knows your name."),
 ("bonk_5", "stat", "bonks", 5, 600, "Kevin Whisperer", "You hit Kevin five times. He says it is a love language."),
 ("snatch_3", "stat", "snatches", 3, 500, "Finders Keepers", "Three parts taken out of Kevin's hands. Kevin has filed a complaint about himself."),
 ("kpi_5", "stat", "kpis", 5, 500, "On Target", "Five KPIs achieved. The slip is proud."),
 ("kpi_25", "stat", "kpis", 25, 2000, "Over Target", "Twenty-five KPIs. The slip is a lot."),
 ("bonus_3", "stat", "full_slips", 3, 1500, "Full Slip, Thrice", "Three full slips. We have run out of ink."),
 ("buy_first", "stat", "purchases", 1, 100, "Valued Customer", "You bought something from HR. HR has never felt so close to anyone."),
 ("buy_10", "stat", "purchases", 10, 800, "Regular", "Ten purchases. Gretchen knows your order."),
 ("junk_5", "owned", "junk", 5, 500, "Clutter With Purpose", "Five useless things. A shelf has been moved for them."),
 ("col_10", "seen", "all", 10, 600, "Curious", "Ten collection entries. You looked at things on purpose."),
 ("col_30", "seen", "all", 30, 2000, "Archivist", "Thirty collection entries. HR has a drawer for you."),
 ("col_all", "seen", "all", 0, 6000, "Completionist", "Everything in the collection. We did not think anyone would."),
 ("all_toys", "seen", "toys", 0, 1000, "Every Toy", "You met every toy. A few of them met you back."),
 ("all_villains", "seen", "villains", 0, 1200, "The Guest List", "Every visitor has come for you. Specifically."),
 ("beat_one", "stat", "villains_beaten", 1, 700, "Visitor Dispatched", "You sent a visitor home. They left a review."),
 ("fish_10", "stat", "fish", 10, 400, "Duet", "Ten fish songs. The fish has a fan club."),
 ("cocoa_10", "stat", "cocoas", 10, 400, "Hot Streak", "Ten cups of cocoa. Your pulse is a rumour."),
 ("week_1", "week", "week", 1, 500, "A Whole Week", "You finished a week. They gave you another."),
 ("week_5", "week", "week", 5, 2500, "Five Weeks", "Five weeks. You are furniture now. Warm furniture."),
]

# collection: cat -> [(id, name, clue, blurb)]
COL = {
 "toys": [
  ("train", "Train", "??? Last seen on a Monday. Four wheels, allegedly.", "A train made of plank. It says choo in your general direction."),
  ("jack", "Jack-In-The-Box", "??? Last seen in week 1. It jumped at someone. Possibly HR.", "The clown inside has seen things. The lid has not."),
  ("bear", "Bear, Mostly", "??? Arrives on a Tuesday. Dances. Nobody asked it to.", "A bear that dances out of habit, not joy."),
  ("rocket", "Rocket, Indoors", "??? Arrives on a Wednesday. Legal has stopped answering.", "A rocket. Indoors. The ceiling has a mark."),
  ("goose", "Goose", "??? Arrives on a Thursday. It is a toy. We are required to say so.", "A goose-shaped toy. It is a toy. We are required to say so."),
  ("vacuum", "Robot Vacuum", "??? Arrives on a Tuesday, and has opinions about the floor.", "It eats things. It judges. It also vacuums, once, by accident."),
  ("monkey", "Monkey With Cymbals", "??? Arrives on a Wednesday. Bring earplugs and a lawyer.", "A monkey with cymbals. A hearing loss in a hat."),
  ("drone", "Drone", "??? Arrives on a Thursday. Also indoors. We have a theme.", "A drone. It drops things. It would like to be left alone."),
  ("nutcracker", "Nutcracker", "??? Arrives on Christmas Eve. It cracks. Do not ask what.", "A nutcracker. It cracks. We stopped asking what."),
 ],
 "presents": [
  ("train", "Train (shipped)", "??? Nobody has been sent one of these. Yet.", "Shipped and accepted. A child will be given a plank with wheels."),
  ("jack", "Jack-In-The-Box (shipped)", "??? Nobody has been sent one of these. Yet.", "Shipped and accepted. A child will be startled, on purpose."),
  ("bear", "Bear (shipped)", "??? Not yet wrapped for a child. Last seen in week 2.", "Shipped and accepted. It will dance at an inconvenient time."),
  ("rocket", "Rocket (shipped)", "??? Not yet wrapped for a child. Please keep it away from the curtains.", "Shipped and accepted. The curtains are fine. For now."),
  ("goose", "Goose (shipped)", "??? Not yet wrapped for a child. HR cannot be held responsible.", "Shipped and accepted. It is a toy. We said."),
  ("vacuum", "Robot Vacuum (shipped)", "??? Last seen in week 2, nowhere near a child.", "Shipped and accepted. The child will be vacuumed."),
  ("monkey", "Monkey (shipped)", "??? A gift nobody dared to wrap.", "Shipped and accepted. The household will remember."),
  ("drone", "Drone (shipped)", "??? Rumoured. Not yet seen in a box.", "Shipped and accepted. It will find a ceiling."),
  ("nutcracker", "Nutcracker (shipped)", "??? Not yet in a box. Last seen: Christmas Eve, glaring.", "Shipped and accepted. The nuts have been warned."),
 ],
 "junk": [
  ("duck", "Duck", "??? Last seen on the belt. Squeaks. We checked.", "A duck. Rubber. Opinionated. Do not ask it to fly."),
  ("fish", "Sad Fish", "??? Last seen in week 1. It was disappointed.", "A sad fish. It is in a very good mood for a sad fish."),
  ("banana", "Banana", "??? Last seen under somebody's foot.", "A banana. The floor's way of saying hello."),
  ("pipe", "Metal Pipe", "??? Heard, not seen. Sounds like a bonk.", "A metal pipe. It has made a lot of people say oh."),
  ("chicken", "Rubber Chicken", "??? Last seen in week 2. It had a plan.", "A rubber chicken. It is thinking about something."),
  ("toilet", "Tiny Toilet", "??? Rumoured. Nobody will say where it came from.", "A tiny toilet. It is clean. It is somehow not for you."),
  ("gun", "Handgun", "??? It came on the belt. Nobody ordered it. Somebody is asleep upstairs.", "A handgun with an orange tip. HR says that makes it a toy. HR is wrong."),
  ("ak47", "AK-47", "??? It has a banana, and it is not a banana.", "An AK-47 with a bow on it. Festive. Loud. Procurement is not taking questions."),
 ],
 "villains": [
  ("krampus", "Krampus", "??? Last seen in week 1, near the sack. The sack was very full.", "He came, he saw, he wanted a word with you about the list."),
  ("humbug", "The Humbug", "??? Last seen in week 2, near the fairy lights. The lights were less.", "He unplugs the cheer and calls it efficiency."),
  ("cat", "The Yule Cat", "??? Last seen near the chute. Something had been eaten.", "A very large cat with an opinion about your scarf."),
  ("mari", "Mari Lwyd", "??? Last seen in week 2. It rhymed. Someone lost.", "A horse skull on a stick that wants to rap battle."),
 ],
 "memos": [],
 "incidents": [
  ("bananaslip", "Slipped On A Banana", "??? Happens to everyone. It has not happened to you.", "You went feet first. The ceiling and you are acquainted."),
  ("bitten", "Bitten By A Present", "??? Last seen in week 2. A toy had teeth.", "A present bit your mitten. It was a lot to take in."),
  ("heist", "Kevin Heist", "??? Kevin has not stolen from you. Yet.", "Kevin walked your work to the Grinder. He waved."),
  ("snatched", "Took It Back", "??? You have not yet taken something out of Kevin's hands.", "You took a part out of Kevin's hands. He gasped, politely."),
  ("bonked", "Bonked Kevin", "??? Kevin has never been hit. He thinks it is a rumour.", "Kevin was hit. Kevin is fine. Kevin is on the floor."),
  ("kevin_slipped", "Kevin Slipped", "??? Kevin has not yet met a banana.", "Kevin slipped on his own banana. A perfect circle."),
  ("pressed", "Pressed The Button", "??? The red button is unpressed. It is watching you.", "You pressed the red button. It said not to. It was right."),
  ("fish", "The Fish Sang", "??? The fish has been quiet. For now.", "The fish sang. It has been in the break room since."),
  ("consequence", "The Wheel Landed", "??? The wheel has not found you. It is thinking.", "The wheel of consequences landed. On you."),
  ("moon_launch", "Went To The Moon", "??? Nobody has been. It is very far. Last seen: week 3.", "You went to the moon. HR did not approve the trip."),
  ("gacha", "Pulled A Lever", "??? You have not paid the machine. The machine remembers.", "You paid the machine. It paid you back, in a way."),
  ("popup_closed", "Closed A Window", "??? You have not closed an HR window. It is waiting.", "You closed an HR window. It had a plan for that."),
 ],
}
MEMO_CLUE = "??? A memo with this number is yet to be pinned. It arrives mid-shift. It always does."
MEMO_BLURB = "Pinned to the wall during a shift. It was read, probably."
CAT_NAMES = {"toys": "Toys", "presents": "Presents", "junk": "Junk", "villains": "Visitors", "memos": "HR Memos", "incidents": "Incidents"}

RANK_GIFT_TEXT = {3: "Brass Nameplate on the bench.", 4: "Your face on the Employee of the Month wall.", 5: "A shelf of trophies on the right wall.",
                  6: "A gilded frame on the punch clock.", 7: "A tinsel chandelier over the bench."}

UI = {
 # break room
 "BR_TITLE": "BREAK ROOM", "BR_SUB": "Gretchen's HR Catalogue, 6th ed.",
 "BR_WALLET": "AURA WALLET", "BR_SPENDABLE": "spendable (rank is not touched)", "BR_EARNED": "this shift", "BR_KPI_HEAD": "KPI SLIP, THIS SHIFT",
 "BR_KPI_NONE": "No KPIs this shift. HR is sorry. Not sorry enough.", "BR_NEXT": "NEXT THING", "BR_NEED": "{n} more", "BR_AFFORD": "You can afford this now.",
 "BR_BACK": "BACK TO WORK", "BR_TAB_tool": "TOOLS", "BR_TAB_look": "LOOKS", "BR_TAB_junk": "USELESS", "BR_TAB_locked": "TEASER SHELF", "BR_TAB_file": "FILE", "BR_TAB_col": "COLLECTION",
 "BR_PAGE": "page {a} / {b}", "BR_PREV": "< PREV", "BR_NEXT_PAGE": "NEXT >", "BR_BUY": "BUY  {n}", "BR_OWNED": "OWNED", "BR_MAX": "MAXED OUT", "BR_EQUIP": "EQUIP", "BR_EQUIPPED": "EQUIPPED", "BR_UNEQUIP": "TAKE OFF",
 "BR_LEVEL": "LEVEL {a} / {b}", "BR_UPGRADE": "UPGRADE  {n}", "BR_TOO_POOR": "{n} MORE", "BR_PAID": "PAID", "BR_INSTALLED": "INSTALLED", "BR_NEW": "NEW",
 "BR_LOCKED_RANK": "Unlocks at rank {n}: {name}", "BR_LOCKED_WEEK": "Unlocks in week {n}", "BR_LOCKED_MS": "Reward for: {name}", "BR_LOCKED_NEED": "Buy {name} first",
 "BR_LOCKED_EMPTY": "Nothing left to tease you with. You have seen the whole shelf.", "BR_NO_SHELF": "The whole catalogue is open. Gretchen is out of surprises.",
 "BR_FOCUS": "Gretchen recommends", "BR_LOOK": "SEE IT", "BR_SHELF_LEAD": "Not yet. But soon, if you are good, or lucky.", "BR_SLOT": "Wearing: {name}",
 "BR_SHIFT_OVER": "Shift {n} filed.", "BR_BOUGHT": "{name}: bought. No refunds. This is a legal sentence.",
 "BR_RANKUP": "PROMOTED", "BR_RANKUP_TO": "You are now: {name}", "BR_RANKUP_NEW": "New in the catalogue", "BR_RANKUP_GIFT": "Workshop change", "BR_RANKUP_OK": "Accept promotion", "BR_RANKUP_NONE": "Nothing new. A raise in feelings only.",
 "BR_RANKUP_FORM": "FORM 7-C: PROMOTION (RAISE NOT ATTACHED)", "CL_FOUND": "Collection: {name}", "BR_MS": "MILESTONE", "BR_MS_REWARD": "+{n} aura",
 # file
 "FL_TITLE": "EMPLOYEE FILE", "FL_SUB": "Confidential. By which we mean everyone has read it.", "FL_RANK": "Rank", "FL_RANK_NEXT": "{n} aura to {name}", "FL_RANK_TOP": "Top rank. There is nowhere up. Gretchen is concerned.",
 "FL_SINCE": "On payroll since week {n}", "FL_MS": "MILESTONES  {a} / {b}", "FL_MS_LOCKED": "???",
 "FL_shifts": "Shifts worked", "FL_shipped": "Presents shipped", "FL_books": "By the book", "FL_rejected": "Rejections", "FL_kpis": "KPIs achieved", "FL_full_slips": "Full KPI slips",
 "FL_earned": "Aura earned, ever", "FL_spent": "Aura spent in the catalogue", "FL_purchases": "Catalogue purchases", "FL_falls": "Falls", "FL_bonks": "Kevin bonks",
 "FL_snatches": "Parts taken back", "FL_fish": "Fish songs", "FL_cocoas": "Cups of cocoa", "FL_best_combo": "Best combo", "FL_villains_beaten": "Visitors dispatched", "FL_best_shift": "Best shift, aura",
 "FL_owned": "Catalogue items owned", "FL_col": "Collection completed",
 "FL_NOTE_1": "Reviewer's note: reliable, if you ignore the falling.", "FL_NOTE_2": "Reviewer's note: shows promise. Promise has been filed.", "FL_NOTE_3": "Reviewer's note: a good egg. Slightly fried.",
 "FL_NOTE_4": "Reviewer's note: do not promote. Keep exactly here, like a plant.",
 # collection
 "CL_TITLE": "COLLECTION", "CL_SUB": "Everything you have met in this building. And everything you have not, yet.", "CL_COUNT": "{a} / {b} found", "CL_SEEN": "First seen week {w}, seen {n} times",
 "CL_UNSEEN": "???", "CL_CAT_toys": "TOYS", "CL_CAT_presents": "PRESENTS", "CL_CAT_junk": "JUNK", "CL_CAT_villains": "VISITORS", "CL_CAT_memos": "HR MEMOS", "CL_CAT_incidents": "INCIDENTS",
 # slip
 "KS_HEAD": "PERSONAL KPIs", "KS_OT": "OVERTIME KPIs", "KS_DONE": "DONE", "KS_BONUS": "FULL SLIP", "KS_BONUS_AURA": "+{n} aura bonus", "KS_REWARD": "+{n}", "KS_SOON": "closes at 5 pm",
 "KS_TIMER": "{a} / {b} s", "KS_KIT": "SLIPPERS {a}   PEN {b}   INTERN {c}",
 "KS_SLIP_HEAD": "KPI ACHIEVED", "KS_MSG": "KPI: {text}  +{n}",
 # perks
 "PK_SLIPPER": "SLIPPERS: banana ignored ({n} left)", "PK_PEN": "TECHNICALLY COMPLIANT", "PK_BELL": "DING", "PK_TRAY": "Spare part", "PK_KNOCK": "PLEASE KNOCK",
 "PK_INTERN_NAP": "zzz", "PK_INTERN_BRING": "INTERN: here is a {part}", "PK_INTERN_SAYS_1": "Brought a {part}! I did not steal it!", "PK_INTERN_SAYS_2": "{part}! For you! Please sign my review!",
 "PK_INTERN_SAYS_3": "One {part}, hot from the cupboard!", "PK_INTERN_SAYS_4": "I found a {part}. Nobody told me not to.",
 "PG_SHELF": "SHELF OF NOTHING", "PG_NEON": "HUSTLE", "PG_PLATE": "ELF", "PG_FRAME_YOU": "YOU (PENDING)",
 "REASON_PEN_1": "{part}: technically compliant. Technically.", "REASON_PEN_2": "Lucky pen says fine. I did not say fine. The pen did.", "REASON_PEN_3": "The pen has signed. I am only the witness.",
 "PAUSE_FILE": "Break room",
}
