import Foundation

public enum MapLanguage: String, CaseIterable, Codable, Identifiable, Sendable {
    case en, ru, es, fr, de, it, pt, vi

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .en: return "English"
        case .ru: return "Русский"
        case .es: return "Español"
        case .fr: return "Français"
        case .de: return "Deutsch"
        case .it: return "Italiano"
        case .pt: return "Português"
        case .vi: return "Tiếng Việt"
        }
    }
}

/// Complete localized strings matching `lot-map/hooks/text.ts` across all 8 languages.
public struct LotStrings: Sendable {
    public let title: String
    public let stations: [StationId: String]
    public let newMessage: String
    public let answerReady: String
    public let turnAborted: String
    public let subagent: String
    public let compacting: String
    public let toMessage: String
    public let atStart: String
    public let running: String
    public let nothingYet: String
    public let idle: String
    public let context: String
    public let webSearch: String
    public let artifact: String
    public let workflow: String
    public let skill: String
    public let loadingTools: String
    public let questionForYou: String
    public let fileForYou: String
    public let language: MapLanguage

    public func stationName(_ id: StationId) -> String {
        stations[id] ?? id.rawValue.capitalized
    }

    public func step(_ n: Int) -> String {
        switch language {
        case .en: return "step \(n)"
        case .ru: return "шаг \(n)"
        case .es: return "paso \(n)"
        case .fr: return "étape \(n)"
        case .de: return "Schritt \(n)"
        case .it: return "passo \(n)"
        case .pt: return "passo \(n)"
        case .vi: return "bước \(n)"
        }
    }

    public func andMore(_ n: Int) -> String {
        switch language {
        case .en: return " and \(n) more"
        case .ru: return " и ещё \(n)"
        case .es: return " y \(n) más"
        case .fr: return " et \(n) de plus"
        case .de: return " und \(n) weitere"
        case .it: return " e altri \(n)"
        case .pt: return " e mais \(n)"
        case .vi: return " và \(n) nữa"
        }
    }

    public func addedContext(_ when: String) -> String {
        switch language {
        case .en: return "added context \(when)"
        case .ru: return "добавил контекст \(when)"
        case .es: return "añadió contexto \(when)"
        case .fr: return "contexte ajouté \(when)"
        case .de: return "Kontext \(when) hinzugefügt"
        case .it: return "contesto aggiunto \(when)"
        case .pt: return "adicionou contexto \(when)"
        case .vi: return "đã thêm ngữ cảnh \(when)"
        }
    }

    public func addedMemory(_ when: String) -> String {
        switch language {
        case .en: return "added memory \(when)"
        case .ru: return "подмешал память \(when)"
        case .es: return "añadió memoria \(when)"
        case .fr: return "mémoire ajoutée \(when)"
        case .de: return "Erinnerungen \(when) hinzugefügt"
        case .it: return "memoria aggiunta \(when)"
        case .pt: return "adicionou memória \(when)"
        case .vi: return "đã thêm ký ức \(when)"
        }
    }

    public func records(_ n: Int, shown: String) -> String {
        switch language {
        case .en: return "\(n) record\(n == 1 ? "" : "s"): \(shown)"
        case .ru: return "записей \(n): \(shown)"
        case .es: return "\(n) registro\(n == 1 ? "" : "s"): \(shown)"
        case .fr: return "\(n) enregistrement\(n > 1 ? "s" : "") : \(shown)"
        case .de: return "\(n) \(n == 1 ? "Eintrag" : "Einträge"): \(shown)"
        case .it: return "\(n) \(n == 1 ? "voce" : "voci"): \(shown)"
        case .pt: return "\(n) registo\(n == 1 ? "" : "s"): \(shown)"
        case .vi: return "\(n) bản ghi: \(shown)"
        }
    }

    public func stopped(_ tool: String) -> String {
        switch language {
        case .en: return "stopped \(tool)"
        case .ru: return "остановил \(tool)"
        case .es: return "detuvo \(tool)"
        case .fr: return "\(tool) arrêté"
        case .de: return "\(tool) gestoppt"
        case .it: return "\(tool) fermato"
        case .pt: return "travou \(tool)"
        case .vi: return "đã dừng \(tool)"
        }
    }

    public func checkBefore(_ tool: String) -> String {
        switch language {
        case .en: return "check before \(tool)"
        case .ru: return "проверка перед \(tool)"
        case .es: return "comprobación antes de \(tool)"
        case .fr: return "vérification avant \(tool)"
        case .de: return "Prüfung vor \(tool)"
        case .it: return "controllo prima di \(tool)"
        case .pt: return "verificação antes de \(tool)"
        case .vi: return "kiểm tra trước \(tool)"
        }
    }

    public func formatDuration(ms: Int) -> String {
        let clamped = max(0, ms)
        if clamped < 1000 {
            switch language {
            case .ru: return "\(clamped) мс"
            default: return "\(clamped) ms"
            }
        }
        let secs = Double(clamped) / 1000.0
        if secs < 60 {
            let formatted = String(format: "%.1f", secs)
            switch language {
            case .en: return "\(formatted) s"
            case .ru: return "\(formatted) с"
            case .es: return "\(formatted) s"
            case .fr, .de, .it, .pt: return "\(formatted.replacingOccurrences(of: ".", with: ",")) s"
            case .vi: return "\(formatted.replacingOccurrences(of: ".", with: ",")) giây"
            }
        }
        let totalSecs = Int(secs.rounded())
        let m = totalSecs / 60
        let s = totalSecs % 60
        if m < 60 {
            switch language {
            case .en, .es, .fr, .it, .pt: return "\(m) min \(s) s"
            case .ru: return "\(m) мин \(s) с"
            case .de: return "\(m) Min. \(s) s"
            case .vi: return "\(m) phút \(s) giây"
            }
        }
        let h = m / 60
        let remM = m % 60
        switch language {
        case .en, .es, .fr, .it, .pt: return "\(h) h \(remM) min"
        case .ru: return "\(h) ч \(remM) мин"
        case .de: return "\(h) Std. \(remM) Min."
        case .vi: return "\(h) giờ \(remM) phút"
        }
    }

    public static func forLanguage(_ lang: MapLanguage) -> LotStrings {
        switch lang {
        case .en:
            return LotStrings(
                title: "Work map",
                stations: [.you: "You", .model: "Model", .memory: "Memory", .files: "Files", .shell: "Shell", .web: "Network", .browser: "Browser", .agents: "Agents", .skills: "Skills", .hooks: "Hooks"],
                newMessage: "new message",
                answerReady: "answer ready",
                turnAborted: "turn interrupted",
                subagent: "subagent",
                compacting: "compacting context",
                toMessage: "to the message",
                atStart: "at session start",
                running: "running",
                nothingYet: "Nothing yet.",
                idle: "Nothing is running.",
                context: "context",
                webSearch: "web search",
                artifact: "artifact",
                workflow: "workflow",
                skill: "skill",
                loadingTools: "loading tools",
                questionForYou: "question for you",
                fileForYou: "file for you",
                language: .en
            )
        case .ru:
            return LotStrings(
                title: "Карта работы",
                stations: [.you: "Ты", .model: "Модель", .memory: "Память", .files: "Файлы", .shell: "Терминал", .web: "Сеть", .browser: "Браузер", .agents: "Агенты", .skills: "Скиллы", .hooks: "Хуки"],
                newMessage: "новое сообщение",
                answerReady: "ответ готов",
                turnAborted: "ход прерван",
                subagent: "субагент",
                compacting: "сжатие контекста",
                toMessage: "к сообщению",
                atStart: "при старте",
                running: "идёт",
                nothingYet: "Пока ничего не было.",
                idle: "Ожидание",
                context: "контекст",
                webSearch: "поиск в сети",
                artifact: "артефакт",
                workflow: "рабочий процесс",
                skill: "скилл",
                loadingTools: "загрузка инструментов",
                questionForYou: "вопрос тебе",
                fileForYou: "файл тебе",
                language: .ru
            )
        case .es:
            return LotStrings(
                title: "Mapa de trabajo",
                stations: [.you: "Tú", .model: "Modelo", .memory: "Memoria", .files: "Archivos", .shell: "Terminal", .web: "Red", .browser: "Navegador", .agents: "Agentes", .skills: "Skills", .hooks: "Hooks"],
                newMessage: "mensaje nuevo",
                answerReady: "respuesta lista",
                turnAborted: "turno interrumpido",
                subagent: "subagente",
                compacting: "compactando el contexto",
                toMessage: "al mensaje",
                atStart: "al iniciar la sesión",
                running: "en curso",
                nothingYet: "Todavía nada.",
                idle: "No hay nada en ejecución.",
                context: "contexto",
                webSearch: "búsqueda web",
                artifact: "artefacto",
                workflow: "flujo de trabajo",
                skill: "skill",
                loadingTools: "cargando herramientas",
                questionForYou: "pregunta para ti",
                fileForYou: "archivo para ti",
                language: .es
            )
        case .fr:
            return LotStrings(
                title: "Carte du travail",
                stations: [.you: "Vous", .model: "Modèle", .memory: "Mémoire", .files: "Fichiers", .shell: "Terminal", .web: "Réseau", .browser: "Navigateur", .agents: "Agents", .skills: "Skills", .hooks: "Hooks"],
                newMessage: "nouveau message",
                answerReady: "réponse prête",
                turnAborted: "tour interrompu",
                subagent: "sous-agent",
                compacting: "compactage du contexte",
                toMessage: "au message",
                atStart: "au démarrage de la session",
                running: "en cours",
                nothingYet: "Rien pour le moment.",
                idle: "Rien en cours.",
                context: "contexte",
                webSearch: "recherche web",
                artifact: "artefact",
                workflow: "workflow",
                skill: "skill",
                loadingTools: "chargement des outils",
                questionForYou: "question pour vous",
                fileForYou: "fichier pour vous",
                language: .fr
            )
        case .de:
            return LotStrings(
                title: "Arbeitskarte",
                stations: [.you: "Du", .model: "Modell", .memory: "Gedächtnis", .files: "Dateien", .shell: "Terminal", .web: "Netzwerk", .browser: "Browser", .agents: "Agenten", .skills: "Skills", .hooks: "Hooks"],
                newMessage: "neue Nachricht",
                answerReady: "Antwort fertig",
                turnAborted: "Durchgang abgebrochen",
                subagent: "Subagent",
                compacting: "Kontext wird komprimiert",
                toMessage: "zur Nachricht",
                atStart: "beim Sitzungsstart",
                running: "läuft",
                nothingYet: "Noch nichts.",
                idle: "Nichts läuft.",
                context: "Kontext",
                webSearch: "Websuche",
                artifact: "Artefakt",
                workflow: "Workflow",
                skill: "Skill",
                loadingTools: "Werkzeuge werden geladen",
                questionForYou: "Frage an dich",
                fileForYou: "Datei für dich",
                language: .de
            )
        case .it:
            return LotStrings(
                title: "Mappa del lavoro",
                stations: [.you: "Tu", .model: "Modello", .memory: "Memoria", .files: "File", .shell: "Terminale", .web: "Rete", .browser: "Browser", .agents: "Agenti", .skills: "Skill", .hooks: "Hook"],
                newMessage: "nuovo messaggio",
                answerReady: "risposta pronta",
                turnAborted: "turno interrotto",
                subagent: "subagente",
                compacting: "compattazione del contesto",
                toMessage: "al messaggio",
                atStart: "all'avvio della sessione",
                running: "in corso",
                nothingYet: "Ancora niente.",
                idle: "Niente in esecuzione.",
                context: "contesto",
                webSearch: "ricerca web",
                artifact: "artefatto",
                workflow: "workflow",
                skill: "skill",
                loadingTools: "caricamento strumenti",
                questionForYou: "domanda per te",
                fileForYou: "file per te",
                language: .it
            )
        case .pt:
            return LotStrings(
                title: "Mapa de trabalho",
                stations: [.you: "Tu", .model: "Modelo", .memory: "Memória", .files: "Ficheiros", .shell: "Terminal", .web: "Rede", .browser: "Navegador", .agents: "Agentes", .skills: "Skills", .hooks: "Hooks"],
                newMessage: "nova mensagem",
                answerReady: "resposta pronta",
                turnAborted: "turno interrompido",
                subagent: "subagente",
                compacting: "a compactar o contexto",
                toMessage: "à mensagem",
                atStart: "no início da sessão",
                running: "em curso",
                nothingYet: "Ainda nada.",
                idle: "Nada em execução.",
                context: "contexto",
                webSearch: "pesquisa na web",
                artifact: "artefacto",
                workflow: "workflow",
                skill: "skill",
                loadingTools: "a carregar ferramentas",
                questionForYou: "pergunta para ti",
                fileForYou: "ficheiro para ti",
                language: .pt
            )
        case .vi:
            return LotStrings(
                title: "Bản đồ công việc",
                stations: [.you: "Bạn", .model: "Mô hình", .memory: "Tâm trí", .files: "File", .shell: "Terminal", .web: "Mạng", .browser: "Browser", .agents: "Tác nhân", .skills: "Kỹ năng", .hooks: "Hooks"],
                newMessage: "tin nhắn mới",
                answerReady: "đã có câu trả lời",
                turnAborted: "lượt bị ngắt",
                subagent: "tác nhân con",
                compacting: "đang nén ngữ cảnh",
                toMessage: "vào tin nhắn",
                atStart: "lúc bắt đầu phiên",
                running: "đang chạy",
                nothingYet: "Chưa có gì.",
                idle: "Không có gì đang chạy.",
                context: "ngữ cảnh",
                webSearch: "tìm kiếm web",
                artifact: "artifact",
                workflow: "quy trình",
                skill: "kỹ năng",
                loadingTools: "đang tải công cụ",
                questionForYou: "câu hỏi cho bạn",
                fileForYou: "file cho bạn",
                language: .vi
            )
        }
    }
}
