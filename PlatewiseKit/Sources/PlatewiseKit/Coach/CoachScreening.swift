import Foundation

extension Coach {
    public static func assessScreening(_ a: ScreeningAnswers) -> ScreeningResult {
        func refer(_ messages: [String]) -> ScreeningResult { ScreeningResult(status: .refer, messages: messages, maxEffort: .light) }
        // A clearance never overrides current symptoms.
        if a.symptoms {
            return refer(["The symptoms you ticked should be checked by a doctor before you start training. If they are happening now or feel severe, call your local emergency number.", "Once they have been checked and have settled, answer these questions again and ready-made routines will open up."])
        }
        if a.clearedByClinician != true {
            var why: [String] = []
            if a.condition && !a.active { why.append("With a heart, metabolic or kidney condition, and some time away from exercise, talk to your doctor before you start.") }
            if a.pregnantOrSurgery { why.append("During pregnancy or after recent surgery, ask your doctor or midwife what kind of lifting suits you now.") }
            if a.under18 { why.append("Ready-made routines are for adults. If you are under 18, ask a doctor and train with a qualified instructor.") }
            if !why.isEmpty { return refer(why + ["When a clinician says you are fine to train, tick that you have been cleared and ready-made routines will open up."]) }
        }
        if !a.active || a.pregnantOrSurgery || a.under18 {
            return ScreeningResult(status: .caution, messages: [
                a.pregnantOrSurgery || a.under18 ? "You have been cleared to train, so your routine stays light to moderate. Follow your clinician's advice where it differs." : "You have not been active lately, so your routine starts light to moderate and leaves plenty in reserve.",
                "After a few steady weeks, answer these questions again to unlock the full routines.",
            ], maxEffort: .light)
        }
        return ScreeningResult(status: .clear, messages: [a.condition ? "You are already active, so you can train. Keep your doctor informed, and stop if you get chest pain, dizziness or unusual breathlessness." : "Nothing here should hold you back. Stop and get help if you ever feel chest pain, faintness or unusual breathlessness."], maxEffort: .normal)
    }
    static func screeningIsOld(_ p: Profile, _ now: Millis) -> Bool { now - p.screeningAt > K.screeningMaxAge }
}
