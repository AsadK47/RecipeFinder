import SwiftUI

// NOTE: Updated 2026-11-10 (owner request): describes today's data flows without promising they can never change,
// so opt-in features (iCloud sync/sharing, accounts) can be added by updating this policy first.
// Updated 2026-11-14 (owner OK in BACKLOG, Data safety 2/4): Section 7 describes the opt-in iCloud sync.
// Updated 2026-11-15 (BACKLOG Inbox): 4.2 lists what stays on the Device (recent searches, update safety copies);
// 5.1/5.2 describe the web search session and kept copies of web pictures.
// Updated 2026-11-20 (owner OK in BACKLOG, Plan slice 4): 4.2/4.3 list the dishes passed on in Plan my week (30 days).
// Updated 2026-11-20 (owner OK in BACKLOG, Groceries slice 3): 4.2/4.3 list the aisle order learned in shop mode.
// Updated 2026-11-22 (BACKLOG Inbox): 4.2 aisle order is per shop, or for trips with no shop chosen (matches AisleOrder).
// Updated 2026-11-23 (owner OK in chat, BACKLOG Needs owner "Privacy policy vs public TestFlight"): 6.4–6.6 and
// Updated 2026-11-29 (two legal reviewers): 10.1 names explicit consent (UK GDPR Art 9(2)(a)) for screenshots that show food preferences.
// 10.1–10.2 describe TestFlight beta feedback (fetch_testflight_feedback.py: public issues + 14-day public artifact).
// Updated 2026-11-24 (BACKLOG Inbox, reviewer): 6.5 names crash reports as public; 7.3 describes share-sheet sharing
// (RecipeDetailToolbar recipe file/text, KitchenShoppingView list text, CookbookShareSheet picture + caption).
// Updated 2026-11-25 (owner OK in chat): 6.5–6.6 — feedback stays in App Store Connect; public issues are content-free
// notices (fetch_testflight_feedback.py `issue_for`), no artifacts.
// Updated 2026-11-27 (BACKLOG Inbox, reviewer 2026-11-25): 6.5 Apple can link its reference number too; 7.3 the
// My Cookbook card shows the cook's latest photo (else the recipe picture or an illustration) and stars
// (CookbookShareCard); 10.2 the Developer deletes the App Store Connect copy on request.
// Updated 2026-11-28 (untrue copy): 4.2/4.3 name shop mode (Shop on Groceries), not "I'm in the shop".
// Updated 2026-11-29 (owner OK, vision reset; DECISIONS "App vision reset": food preferences are health data → device
// only): 4.2 lists food preferences (FoodPreferencesManager: LocalStore only — not Core Data, so no iCloud sync and not
// in BackupArchive); 4.3 Reset clears them (removeAll + clearAll).
// Updated 2026-12-11 (Settings audit 2b, path only): 4.3, 7.1 and the rights list name the new Settings › iCloud & data rows.
// Updated 2026-12-04 (untrue copy, two reviewers): 4.2 food preferences choose what the Application suggests —
// Discover and Plan my week (MealPlanningView+Actions `preferences:`), not Discover alone; 10.1 capital "Your".
// Updated 2026-12-15 (untrue copy, two reviewers): 4.2 food preferences also filter the Recipes list (Fits you,
// RecipeFilterCriteria.fitsYouOnly) and show whether a recipe fits (RecipeDietNotice: card mark, recipe page card).
// (The 2026-11-23 public-issue/artifact design above is superseded by 2026-11-25.) Open legal questions: the US transfer
// safeguard per provider, and a short written legitimate-interests assessment for beta feedback.
// Updated 2026-12-16 (Data safety 4/4, RecipeModel 18): 7.2 and 9.1 describe Recently deleted (recipes kept at least
// 30 days, then removed; Settings › iCloud & data › Recently deleted).
// Flagged for legal review: minimum age is stated as 13 (UK age of digital consent under UK GDPR).
// This copy is drafted from the code's real data flows; have a solicitor review before App Store submission.
struct PrivacyPolicyView: View {
    var body: some View {
        LegalDocumentScaffold(title: "Privacy Policy", subtitle: "Last Updated: \(LegalDocument.privacyPolicy.lastUpdated)") {
            Group {
                SectionTitle("1. Interpretation and Definitions")

                BodyText("1.1 In this Privacy Policy:")
                LegalBulletPoint("\"Developer\", \"we\", \"us\" or \"our\" means Asad Khan, an individual based in England and Wales.")
                LegalBulletPoint("\"Application\" means the RecipeFinder mobile application software.")
                LegalBulletPoint("\"User\", \"you\" or \"your\" means the individual accessing or using the Application.")
                LegalBulletPoint("\"Personal Information\" means any information relating to an identified or identifiable natural person.")
                LegalBulletPoint("\"Device\" means any device that can access the Application, such as an iPhone or iPad.")
            }

            Group {
                SectionTitle("2. Our Approach to Privacy")

                BodyText("2.1 The Application is designed to be private by default. In the current version, information you enter or generate is stored on your Device (and, if you turn on iCloud sync, in your own iCloud account) and is not collected by, or accessible to, the Developer, except where the Application retrieves content from the internet for features you use (see Section 5) and feedback you choose to send while testing a beta version (see Sections 6.4 to 6.6).")

                BodyText("2.2 We will only collect or share Personal Information in the ways described in this Privacy Policy. If we introduce a feature that would handle your information differently, we will update this Privacy Policy before that feature is made available, and any such feature will be optional.")

                SectionTitle("3. Accounts")

                BodyText("3.1 The current version of the Application does not require an account or sign-in. You can use its features without providing any Personal Information. Any name or photo you add to your profile is stored on your Device (and in your own iCloud account if you turn on iCloud sync — see Section 7).")
            }

            Group {
                SectionTitle("4. Information Stored on Your Device")

                BodyText("4.1 The following is created and held on your Device (and, if you turn on iCloud sync, in your own iCloud account — see Section 7):")
                LegalBulletPoint("Recipes you create or import, including ingredients, instructions, notes, tags, cuisine, dietary information, favourites and the original text a recipe was imported from")
                LegalBulletPoint("Meal plans, shopping lists (including shop names) and kitchen inventory")
                LegalBulletPoint("Collections, cooking history, ratings and achievements")
                LegalBulletPoint("Photos you add to recipes, together with your profile name, chef type and any profile photo")

                BodyText("4.2 The following is held on your Device:")
                LegalBulletPoint("Your app preferences and settings")
                LegalBulletPoint("Your recent web searches, so you can repeat them")
                LegalBulletPoint("The dishes you passed on in Plan my week, kept for 30 days so your next week's cards lead with something fresh")
                LegalBulletPoint("Your food preferences, if you choose to give them: the diets you follow and the allergens and foods you'd like left out of suggestions. They can reveal health information, such as an allergy. They are used on your Device to choose which recipes the Application suggests, to leave recipes that don't fit them out of your recipe list while the Fits you filter is on, and to show on a recipe whether it fits them. They are not sent to the Developer, are not synced by iCloud sync (Section 7) and are not included in a backup file you export; they are included in your Device's own backups (Section 4.4), and they can appear in a screenshot you choose to send with beta feedback (Section 6.4), so you may wish to keep them out of view when you take one. Leaving out recipes that list an allergen is a guide, not a promise that a recipe is free of it: always check ingredient labels.")
                LegalBulletPoint("The order you usually shop the aisles in, for each shop you choose, and for trips with no shop chosen, learned from your ticks in shop mode (Shop on Groceries), so your list follows your route")
                LegalBulletPoint("Copies of pictures from recipe websites, so imported recipes show their picture offline")
                LegalBulletPoint("Up to three safety copies of your recipe database, made before an app update changes how it is stored, to help recover your recipes if an update goes wrong. Newer copies replace older ones after later updates, and they are kept out of device backups.")
                LegalBulletPoint("If your recipe database can't be opened, a copy of it set aside so it can be recovered")

                BodyText("4.3 Reset (Settings > iCloud & data > Reset) clears the information in Section 4.1, your recent web searches, the dishes you passed on in Plan my week, the aisle order learned in shop mode (Shop on Groceries), your food preferences, the copies of website pictures and your app preferences and settings (your iCloud sync choice is kept), and restores the sample recipes. The safety copies and set-aside database copies stay until you uninstall the Application.")

                BodyText("4.4 Your Device's own backups (iCloud Backup or a computer) include this information, except the safety copies, and are managed by Apple or your computer.")
            }

            Group {
                SectionTitle("5. Network Activity")

                BodyText("5.1 Recipe import. When you import a recipe by supplying a URL (directly or via the share sheet), the Application retrieves content directly from the website you specify. The Developer does not intermediate, store copies of, or monitor those requests. What you type in a web search is sent to the search engine you choose (change it in Settings > Recipe Search) and is handled under that engine's privacy policy. Web searches and the pages you open from them load directly from the search engine or website you choose, in a private browsing session that is cleared when you close the search. Your recent searches are kept on your Device so you can repeat them; Reset clears them.")

                BodyText("5.2 Images. When a recipe you import has a picture from a website, the Application downloads it directly from that address in the background (on each of your devices, if iCloud sync is on) and keeps a copy on your Device so the picture shows offline. No information about you is sent to those sources beyond what is required to request the image.")

                BodyText("5.3 On-device processing. Where supported, recipe text interpretation (using Apple's on-device foundation models) and photo text recognition (using Apple's Vision framework) run entirely on your Device. The text and photos you process are not sent to the Developer or any third party. To offer to import a copied recipe link, the Application asks iOS whether your clipboard holds a web link, which does not reveal its contents; it reads the clipboard when you tap Paste.")

                BodyText("5.4 The Application does not integrate with any third-party analytics services, advertising networks, or tracking technologies, and does not use advertising identifiers.")
            }

            Group {
                SectionTitle("6. Apple Services")

                BodyText("6.1 In-app purchases. If the Application offers optional paid features, purchases are processed by Apple under Apple's terms and privacy policy. The Developer does not receive or store your payment card details.")

                BodyText("6.2 Notifications. The Application may schedule local notifications (such as cooking timers and meal reminders) on your Device, only with your permission.")

                BodyText("6.3 Ratings. The Application may ask you to rate it using Apple's standard prompt. No information is collected through this prompt.")

                BodyText("6.4 Beta testing. If you test a beta version through Apple's TestFlight, feedback you choose to send (your comment, any screenshots and any crash report) reaches the Developer through Apple, under Apple's TestFlight terms and privacy policy. Apple includes the time you sent it, your email address where Apple shares it, and technical details about your device such as its model, iOS version, language, time zone, network type, battery level and free storage. The Developer uses this to fix and improve the Application.")

                BodyText("6.5 So the Developer knows it has arrived, a short notice with the kind of feedback, its date and Apple's reference number (which only the Developer and Apple can link back to you) is posted in the Application's public GitHub project. Your comment, screenshots, crash report and device details stay in App Store Connect, where the Developer reads them, under Apple's retention.")

                BodyText("6.6 To fix a problem you report, the Developer writes what needs doing in the Developer's own words on that notice, leaving out anything that identifies you, and may work on it with AI coding tools (currently Anthropic's Claude). Your feedback is held by Apple, the notice and the Developer's notes by GitHub, and the Developer's notes may be shared with Anthropic; these companies may process them in the United States under the safeguards in their own terms. To have your feedback deleted, contact the Developer (Section 13); deleting it includes removing the notice.")

                SectionTitle("7. Optional Sync and Sharing")

                BodyText("7.1 iCloud sync. You can turn on iCloud sync in Settings > iCloud & data > iCloud sync. It is off until you turn it on. Turning it on or off takes effect the next time you open the Application. While it is on, everything described in Section 4.1, including photos you add to recipes, is stored in the private database of your own iCloud account, using Apple's CloudKit service under Apple's terms and privacy policy, and kept up to date on each device signed in to that account. Each device fetches its own copy of pictures from recipe websites (Section 5.2). The Developer cannot access your iCloud account or the data in it.")

                BodyText("7.2 You can turn iCloud sync off at any time in the same place; sync stops the next time you open the Application, and your data stays on your Device. Data already stored in iCloud stays in your iCloud account until you remove it, which you can do in your device's iCloud settings. While sync is on, deleting data in the Application removes it from your iCloud account and from every device signed in to it. Deleting a recipe moves it to Recently deleted, where it is kept for at least 30 days and then removed from your iCloud account and every device signed in to it, once your Device has caught up with iCloud; deleting it there or using Reset removes it straight away. Reset keeps your iCloud sync choice. If you turn sync off, make changes (including deletions) and later turn it back on, the Application then sends those changes to your iCloud account and to every device signed in to it.")

                BodyText("7.3 Sharing. Through the iOS share sheet you can share a recipe (as a recipe file or as text), your shopping list (as text) and a My Cookbook page. A shared page is a picture of the dish (your latest photo of it if you've added one, otherwise the recipe's picture or an illustration) with its name, how many times you've made it and when you last made it, and your star rating if you gave one; a caption with the name, count and date goes with it. You can also save a backup file of your data wherever you choose (Section 9.1). What you share goes to the people and apps you choose, who can see and keep it, and is handled from then on under their terms; the Application does not send the Developer a copy. Any future feature that shares content in a new way will be off until you turn it on, and this Privacy Policy will be updated to describe it before it is released.")
            }

            Group {
                SectionTitle("8. Data Security")

                BodyText("8.1 Data held on your Device is protected by your Device's own security, and data held in iCloud by Apple's. The Developer does not hold copies of it; beta feedback you choose to send is handled as described in Sections 6.4 to 6.6.")

                BodyText("8.2 The Developer recommends that you secure your Device with a strong passcode, and keep device encryption enabled.")

                SectionTitle("9. Your Rights and Control")

                BodyText("9.1 You stay in control of your data. You may at any time:")
                LegalBulletPoint("Export your recipes and other data via Settings > iCloud & data > Backup & restore (photos are not included in the export)")
                LegalBulletPoint("Delete your data via Settings > iCloud & data > Reset")
                LegalBulletPoint("Restore a recipe you deleted from Settings > iCloud & data > Recently deleted, where it and its photos are kept for at least 30 days and then removed (with iCloud sync on, from your iCloud account and every device signed in to it, once your Device has caught up with iCloud); you can also delete it there straight away")
                LegalBulletPoint("Remove all data from your Device by uninstalling the Application (data in your iCloud account is removed as described in Section 7.2)")
            }

            Group {
                SectionTitle("10. Data Protection Laws")

                BodyText("10.1 The Application is designed to comply with the UK General Data Protection Regulation (UK GDPR) and the Data Protection Act 2018. Because the Developer does not collect or receive the information you enter, the Developer does not act as a data controller of that information for most purposes. For beta feedback you choose to send (Sections 6.4 to 6.6), the Developer is the data controller and relies on legitimate interests (fixing and improving the Application). If a screenshot you send shows health information or beliefs, such as your food preferences, the Developer relies on your explicit consent, given by choosing to send it; you can withdraw it at any time by asking for it to be deleted (Section 10.2). Your feedback stays in App Store Connect under Apple's retention, and the notice stays in the public project, each until you ask for it to be deleted. If another feature changes this, this Privacy Policy will set out the lawful basis, retention period and your rights for that feature.")

                BodyText("10.2 For beta feedback, you can ask the Developer for a copy of it, to correct or delete it, or to stop using it, by contacting the Developer (Section 13). You can also complain to the Information Commissioner's Office (ico.org.uk). The Developer acts on the copy it controls, including deleting your feedback from App Store Connect when you ask and it can be identified as yours; any copies Apple keeps for its own purposes are handled under Apple's privacy policy.")

                SectionTitle("11. Children's Privacy")

                BodyText("11.1 The Application is not directed to children under the age of 13, and you should not use the Application if you are under 13.")

                SectionTitle("12. Changes to This Privacy Policy")

                BodyText("12.1 The Developer may amend this Privacy Policy at any time. The date of the most recent revision is shown at the top of this Privacy Policy.")

                BodyText("12.2 Material changes will be notified through the Application before they take effect. Where a change relies on your consent, we will ask for it rather than treat continued use as consent.")
            }

            Group {
                SectionTitle("13. Contact Information")

                BodyText("13.1 For enquiries regarding this Privacy Policy, you may contact:")
                BodyText("Asad Khan")
                BodyText("Email: recipefinderuk@gmail.com")
                BodyText("Website: recipefinder.uk")
            }
        }
    }
}
