import Foundation

// MARK: - Offline Relevance-Gated Fallback

extension NebliiTaskSuggestionEngine {
    private struct DomainListTemplate {
        let keywords: [String]
        let englishItems: [(title: String, duration: Int, priority: TaskPriority)]
        let spanishItems: [(title: String, duration: Int, priority: TaskPriority)]
    }

    private static let spanishSignalMarkers: Set<String> = [
        "supermercado", "mercado", "despensa", "compras", "mandado", "comida", "alimentos", "abarrotes",
        "trabajo", "proyecto", "oficina", "carrera", "lanzamiento", "equipo", "entrega", "cliente", "negocio",
        "gimnasio", "ejercicio", "entrenamiento", "entrenar", "correr", "salud", "bienestar", "rutina", "pesas",
        "estudio", "estudiar", "escuela", "examen", "clase", "curso", "universidad", "tarea", "aprender", "lectura",
        "casa", "hogar", "limpiar", "limpieza", "depa", "departamento", "cocina", "ropa", "mantenimiento", "quehacer",
        "finanzas", "cuenta", "cuentas", "impuestos", "presupuesto", "dinero", "banco", "factura", "pagos", "ahorro",
        "gastos", "viaje", "viajar", "vuelo", "vacaciones", "maleta", "equipaje", "itinerario", "aeropuerto",
        "pasaporte", "pendientes", "semana", "comprar", "hacer", "revisar", "pagar", "lista"
    ]

    private static let domainTemplates: [DomainListTemplate] = [
        DomainListTemplate(
            keywords: [
                "grocer", "supermarket", "pantry", "shopping", "market", "meal", "food",
                "súper", "supermercado", "mercado", "despensa", "compras", "mandado", "comida", "alimentos", "abarrotes"
            ],
            englishItems: [
                ("Check pantry and fridge staples before shopping", 10, .medium),
                ("Pick up fresh produce and weekly proteins", 25, .medium),
                ("Restock household basics (soap, paper goods)", 15, .low),
                ("Prep washed fruit and grab-and-go snacks", 15, .low)
            ],
            spanishItems: [
                ("Revisar despensa y refrigerador antes de comprar", 10, .medium),
                ("Comprar frutas, verduras y proteínas de la semana", 25, .medium),
                ("Reponer básicos del hogar (jabón y papel)", 15, .low),
                ("Preparar fruta lavada y snacks rápidos para llevar", 15, .low)
            ]
        ),
        DomainListTemplate(
            keywords: [
                "work", "sprint", "product", "project", "office", "career", "engineering", "design", "launch",
                "trabajo", "proyecto", "oficina", "carrera", "diseño", "lanzamiento", "equipo", "entrega", "cliente", "negocio"
            ],
            englishItems: [
                ("Unblock highest-impact deliverable for this sprint", 45, .high),
                ("Follow up on open reviews or pending decisions", 15, .medium),
                ("Write a brief progress update for stakeholders", 15, .low),
                ("Clean up open notes and capture next milestone", 20, .low)
            ],
            spanishItems: [
                ("Desbloquear el entregable más importante de la semana", 45, .high),
                ("Dar seguimiento a revisiones o decisiones pendientes", 15, .medium),
                ("Enviar actualización breve de avances al equipo", 15, .low),
                ("Ordenar notas abiertas y definir el siguiente hito", 20, .low)
            ]
        ),
        DomainListTemplate(
            keywords: [
                "fitness", "workout", "gym", "run", "training", "health", "wellness", "exercise",
                "gimnasio", "ejercicio", "entrenamiento", "entrenar", "correr", "salud", "bienestar", "rutina", "cardio", "pesas"
            ],
            englishItems: [
                ("Complete 10-minute mobility and warm-up routine", 10, .medium),
                ("Log workout weights, pace, or recovery notes", 10, .low),
                ("Pack gym gear and refill electrolyte bottle", 10, .low),
                ("Schedule next training session on the calendar", 10, .medium)
            ],
            spanishItems: [
                ("Hacer 10 minutos de movilidad y calentamiento", 10, .medium),
                ("Registrar pesos, ritmo o notas de recuperación", 10, .low),
                ("Preparar ropa de entrenamiento y llenar botella de agua", 10, .low),
                ("Agendar la próxima sesión de entrenamiento", 10, .medium)
            ]
        ),
        DomainListTemplate(
            keywords: [
                "study", "school", "exam", "class", "course", "university", "homework", "research", "learn",
                "estudio", "estudiar", "escuela", "examen", "clase", "curso", "universidad", "tarea", "investigación", "aprender"
            ],
            englishItems: [
                ("Review weak-spot flashcards from last session", 20, .high),
                ("Summarize key concepts in your own words", 25, .medium),
                ("Complete one timed practice set without notes", 30, .high),
                ("List open questions to resolve before the deadline", 15, .low)
            ],
            spanishItems: [
                ("Repasar tarjetas de los temas más difíciles", 20, .high),
                ("Resumir conceptos clave con tus propias palabras", 25, .medium),
                ("Resolver una práctica cronometrada sin apuntes", 30, .high),
                ("Anotar dudas pendientes para resolver antes del examen", 15, .low)
            ]
        ),
        DomainListTemplate(
            keywords: [
                "home", "house", "clean", "chore", "apartment", "kitchen", "laundry", "maintenance",
                "casa", "hogar", "limpiar", "limpieza", "depa", "departamento", "cocina", "lavandería", "ropa", "mantenimiento"
            ],
            englishItems: [
                ("Clear and wipe kitchen counters and sink", 15, .medium),
                ("Run and fold one load of laundry", 30, .medium),
                ("Sort mail, packages, and recycling", 15, .low),
                ("Vacuum high-traffic floors and rugs", 20, .low)
            ],
            spanishItems: [
                ("Despejar y limpiar barra de cocina y fregadero", 15, .medium),
                ("Poner una carga de ropa y doblarla al terminar", 30, .medium),
                ("Ordenar correo, paquetes y reciclaje", 15, .low),
                ("Barrer o aspirar las zonas más transitadas", 20, .low)
            ]
        ),
        DomainListTemplate(
            keywords: [
                "finance", "bill", "tax", "budget", "money", "bank", "invoice", "admin",
                "finanzas", "cuenta", "cuentas", "impuestos", "presupuesto", "dinero", "banco", "factura", "pagos", "ahorro"
            ],
            englishItems: [
                ("Review upcoming bills and autopay due dates", 15, .high),
                ("Reconcile recent transactions and receipts", 20, .medium),
                ("Cancel unused subscriptions or recurring charges", 15, .medium),
                ("Check monthly savings or budget target", 15, .low)
            ],
            spanishItems: [
                ("Revisar próximos pagos y fechas de vencimiento", 15, .high),
                ("Conciliar movimientos recientes y recibos", 20, .medium),
                ("Cancelar suscripciones o cargos recurrentes sin uso", 15, .medium),
                ("Revisar meta mensual de ahorro y presupuesto", 15, .low)
            ]
        ),
        DomainListTemplate(
            keywords: [
                "travel", "trip", "flight", "vacation", "pack", "hotel", "itinerary",
                "viaje", "viajar", "vuelo", "vacaciones", "maleta", "equipaje", "itinerario", "aeropuerto", "pasaporte"
            ],
            englishItems: [
                ("Confirm flight check-in, boarding pass, and ID", 10, .high),
                ("Pack chargers, adapters, and travel toiletries", 20, .medium),
                ("Download offline maps and hotel confirmation", 10, .medium),
                ("Set travel notifications and home lock-up checklist", 10, .low)
            ],
            spanishItems: [
                ("Confirmar check-in, pase de abordar e identificación", 10, .high),
                ("Empacar cargadores, adaptadores y artículos de aseo", 20, .medium),
                ("Descargar mapas sin conexión y reserva de hospedaje", 10, .medium),
                ("Revisar lista de seguridad de casa antes de salir", 10, .low)
            ]
        )
    ]

    static func isLikelySpanishSignal(_ signal: String) -> Bool {
        let spanishCharacters = CharacterSet(charactersIn: "áéíóúüñ¿¡ÁÉÍÓÚÜÑ")
        if signal.rangeOfCharacter(from: spanishCharacters) != nil {
            return true
        }
        let tokens = signal.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        return tokens.contains { spanishSignalMarkers.contains($0) }
    }

    static func deterministicListSuggestions(
        for context: NebliiListSuggestionContext,
        refreshSeed: Int,
        maxCount: Int
    ) -> [TodoSuggestedTask] {
        // Strict relevance gate: only suggest offline when the list itself clearly matches a domain.
        let listSignal = [
            context.listName ?? "",
            context.listDetails,
            context.listCategory ?? ""
        ]
        .joined(separator: " ")
        .trimmingCharacters(in: .whitespacesAndNewlines)
        .lowercased()

        let taskSignal = context.existingTaskTitles.prefix(6).joined(separator: " ").lowercased()
        let combinedSignal = listSignal.isEmpty ? taskSignal : "\(listSignal) \(taskSignal)"
        guard !combinedSignal.isEmpty else { return [] }

        guard let matchedTemplate = domainTemplates.first(where: { template in
            template.keywords.contains { combinedSignal.contains($0) }
        }) else {
            return []
        }

        let localizedItems = isLikelySpanishSignal(combinedSignal)
            ? matchedTemplate.spanishItems
            : matchedTemplate.englishItems

        let candidates: [TodoSuggestedTask] = localizedItems.compactMap { entry in
            let style = TaskBreakdownEngine.inferVisualStyle(forTitle: entry.title)
            let slug = entry.title.folding(options: .diacriticInsensitive, locale: .current)
                .lowercased()
                .replacingOccurrences(of: "[^a-z0-9]+", with: "-", options: .regularExpression)
            return TodoSuggestedTask(
                id: "list-\(slug)",
                title: entry.title,
                emoji: style.emoji,
                durationMinutes: entry.duration,
                badgeColor: style.color,
                priority: entry.priority
            )
        }

        let filtered = filterSuggestedTasks(candidates, context: context, maxCount: candidates.count)
        guard !filtered.isEmpty else { return [] }
        let offset = refreshSeed % filtered.count
        let rotated = Array(filtered[offset...]) + Array(filtered[..<offset])
        return Array(rotated.prefix(maxCount))
    }
}
