import Foundation

enum Stage: Int, CaseIterable {
    case breath, inquiry, feelings
    var name: String { ["Пранаяма","Кто я?","Исследование чувств"][rawValue] }
    var cues: [String] {
        switch self {
        case .breath: return [
            "Расслабьте плечи. Дышите свободно. Представьте, как на вдохе свет спускается от макушки вдоль позвоночника к крестцу, а на выдохе поднимается к центру головы и расходится лучами.",
            "Заметьте, как на вдохе мягко движется живот.",
            "Следуйте вниманием за светом от макушки к крестцу.",
            "На выдохе проследите обратный путь до центра головы.",
            "Сохраняйте удобный для вас ритм дыхания.",
            "Представьте лучи, расходящиеся из центра головы.",
            "Если отвлеклись, вернитесь к движению света.",
            "Позвольте свету постепенно заполнить тело.",
            "Почувствуйте всё тело как единое пространство света.",
            "Отпустите образ и понаблюдайте за дыханием."]
        case .inquiry: return [
            "Мысленно произнесите «я». Прислушайтесь, откуда прозвучало это слово. Где вы ощущаете себя?",
            "Произнесите «я» так же просто, как в словах «я здесь».",
            "Где я?",
            "Если отклик появился в груди или голове, присмотритесь к нему.",
            "Кто замечает это ощущение?",
            "Если появился мысленный ответ, кому он пришёл?",
            "Снова тихо произнесите «я». Откуда оно звучит?",
            "Можно ли заметить того, кто наблюдает?",
            "Кто я?",
            "Оставьте вопрос открытым. Побудьте в тишине."]
        case .feelings: return [
            "Почувствуйте опору. Вспомните недавнее лёгкое огорчение. Заметьте, где оно отзывается в теле. Если станет тяжело, откройте глаза и вернитесь к ощущениям опоры.",
            "Отпустите рассказ о случившемся. Что ощущается сейчас?",
            "Где в теле это чувство заметнее всего?",
            "Есть ли у ощущения границы?",
            "Заметьте, меняется ли чувство со временем.",
            "Есть ли внутри ощущения движение или тепло?",
            "Мягко верните внимание к самому ощущению.",
            "Кто сейчас замечает это чувство?",
            "Отпустите воспоминание. Почувствуйте тело целиком.",
            "Ощутите опору под ногами. Прислушайтесь к звукам вокруг."]
        }
    }
}

struct Plan {
    let minutes: [Int]
    let mode: Int
    var stages: [Stage] { Stage.allCases.filter { minutes[$0.rawValue] > 0 } }
    var total: Int { minutes.reduce(0,+) * 60 }
    func length(_ s: Stage) -> Int { minutes[s.rawValue] * 60 }
    func cue(_ s: Stage, at seconds: Int) -> String? {
        guard mode > 0 else { return nil }
        let count = minutes[s.rawValue] / 5
        let ids = mode == 1 ? [0] : mode == 2 ? Array([0,2,4,6,8].prefix(count+1)) :
            [[0,2,8],[0,2,4,6,8],[0,1,2,4,6,7,8,9],Array(0...9)][count-1]
        let index = min(ids.count-1, seconds * ids.count / length(s))
        return s.cues[ids[index]]
    }
}

struct Session {
    let plan: Plan
    var anchor: Date
    var offset = 0
    var paused = false
    func elapsed(_ date: Date) -> Int {
        min(plan.total, offset + (paused ? 0 : max(0,Int(date.timeIntervalSince(anchor)))))
    }
    mutating func toggle(_ date: Date) {
        offset = elapsed(date)
        anchor = date
        paused.toggle()
    }
    func position(_ date: Date) -> (index: Int, stage: Stage, remaining: Int)? {
        var time = elapsed(date)
        for (i,s) in plan.stages.enumerated() {
            let duration = plan.length(s)
            if time < duration { return (i,s,duration-time) }
            time -= duration
        }
        return nil
    }
    mutating func skip(_ date: Date) {
        offset = elapsed(date) + (position(date)?.remaining ?? 0)
        anchor = date
    }
}

enum Gong: String, CaseIterable {
    case deep, soft, silent
    static func stored(_ value: String?) -> Gong {
        Gong(rawValue: value ?? "") ?? .deep
    }

    var resource: String? { self == .silent ? nil : rawValue }

    var title: String {
        switch self {
        case .deep: "Глубокий"
        case .soft: "Мягкий"
        case .silent: "Без гонга"
        }
    }
}

struct GongBoundary {
    private var last = -1

    mutating func shouldRing(_ session: Session, at now: Date, active: Bool) -> Bool {
        let index = session.position(now)?.index ?? session.plan.stages.count
        guard index != last else { return false }
        last = index
        return active && !session.paused
    }
}
