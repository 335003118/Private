import Foundation

// MARK: - 枚举

/// 记工类型：点工 / 包工 / 工量
enum WorkKind: String, Codable, CaseIterable, Identifiable {
    case point
    case lump
    case quantity

    var id: String { rawValue }

    var title: String {
        switch self {
        case .point: return "点工"
        case .lump: return "包工"
        case .quantity: return "工量"
        }
    }

    /// 修改页标题：修改点工 / 修改包工 / 修改工量
    var editTitle: String { "修改\(title)" }
}

/// 上下午：默认“上下午”表示干了一整天
enum DayPart: String, Codable, CaseIterable, Identifiable {
    case full = "上下午"
    case morning = "上午"
    case afternoon = "下午"
    case night = "晚上"

    var id: String { rawValue }
}

/// 借支 / 结算
enum FinanceKind: String, Codable, CaseIterable, Identifiable {
    case loan = "借支"
    case settle = "结算"

    var id: String { rawValue }
}

// MARK: - 项目

/// 记工项目：带自己的单价（上班 元/个工、加班 元/小时）
struct WorkProject: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    /// 上班单价：元/个工
    var dayWage: Double
    /// 加班单价：元/小时
    var overtimeRate: Double
    /// 一个工的单位叫法
    var unitName: String = "个工"
    /// 工量单位，如 件、米、平方
    var quantityUnit: String = "件"
    var createdAt: Date = Date()

    init(
        id: UUID = UUID(),
        name: String,
        dayWage: Double = 169,
        overtimeRate: Double = 17,
        unitName: String = "个工",
        quantityUnit: String = "件",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.dayWage = dayWage
        self.overtimeRate = overtimeRate
        self.unitName = unitName
        self.quantityUnit = quantityUnit
        self.createdAt = createdAt
    }
}

// MARK: - 记工记录

/// 一条记工记录（点工 / 包工 / 工量都共用这一个结构）
struct WorkRecord: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var date: Date
    var projectID: UUID
    var kind: WorkKind = .point

    // 点工
    /// 上班工数：1 个工、0.4 个工……
    var days: Double = 1
    /// 是否用“选小时”的方式记上班
    var byHour: Bool = false
    /// 选小时时的上班小时数
    var workHours: Double = 0
    /// 上下午 / 上午 / 下午 / 晚上
    var dayPart: DayPart = .full
    /// 休息
    var isRest: Bool = false
    /// 加班小时数（0 表示无加班）
    var overtimeHours: Double = 0

    // 包工：整包总价
    var lumpAmount: Double = 0

    // 工量：数量 × 单价
    var quantity: Double = 0
    var unitPrice: Double = 0
    var unitName: String = "件"

    // 记这一笔时的单价快照
    var dayWage: Double = 169
    var overtimeRate: Double = 17
    /// 这一笔的工钱
    var amount: Double = 169
    /// 手动修改过工钱时保存修改后的金额；nil 表示按上班/加班自动计算
    var manualAmount: Double? = nil

    var note: String = ""
    /// 照片文件名（存在本机 Application Support/JiGong/Photos 下）
    var photos: [String] = []
    var createdAt: Date = Date()

    /// 上班折算的工数（选小时时按 8 小时 = 1 个工）
    func workDays(standardHours: Double = 8) -> Double {
        if kind != .point || isRest { return 0 }
        if byHour {
            return workHours / max(standardHours, 1)
        }
        return days
    }

    /// 重新计算工钱（手动改过金额就按手动金额，不再被自动计算覆盖）
    func recalculated(standardHours: Double = 8) -> WorkRecord {
        var r = self
        if let manual = manualAmount {
            r.amount = ((max(0, manual)) * 100).rounded() / 100
            return r
        }
        switch kind {
        case .point:
            if isRest {
                r.amount = 0
            } else {
                let normal = r.workDays(standardHours: standardHours) * r.dayWage
                let overtime = r.overtimeHours * r.overtimeRate
                r.amount = ((normal + overtime) * 100).rounded() / 100
            }
        case .lump:
            r.amount = r.lumpAmount
        case .quantity:
            r.amount = ((r.quantity * r.unitPrice) * 100).rounded() / 100
        }
        return r
    }

    /// 列表里的一行说明，例如“点工 · 1个工 · 加班2时”
    var detailText: String {
        switch kind {
        case .point:
            if isRest { return "休息" }
            var parts: [String] = []
            if byHour {
                parts.append("上班 \(Fmt.hours(workHours)) 小时")
            } else {
                parts.append("上班 \(Fmt.days(days)) 个工")
            }
            if dayPart != .full { parts.append(dayPart.rawValue) }
            if overtimeHours > 0 { parts.append("加班 \(Fmt.hours(overtimeHours)) 小时") }
            return parts.joined(separator: " · ")
        case .lump:
            return "包工 \(Fmt.money(lumpAmount)) 元"
        case .quantity:
            return "工量 \(Fmt.days(quantity))\(unitName) × \(Fmt.money(unitPrice)) 元"
        }
    }
}

// MARK: - 借支 / 结算

struct FinanceRecord: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var date: Date
    var projectID: UUID
    var kind: FinanceKind = .loan
    var amount: Double = 0
    var note: String = ""
    var createdAt: Date = Date()
}
