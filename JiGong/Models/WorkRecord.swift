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
    /// 加班是否按“个工/工天”算（为空或 false 表示按小时算）
    var overtimeByDay: Bool? = nil
    /// 加班按工天算时，1 个工的加班费
    var overtimeDayWage: Double? = nil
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
        overtimeByDay: Bool? = nil,
        overtimeDayWage: Double? = nil,
        unitName: String = "个工",
        quantityUnit: String = "件",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.dayWage = dayWage
        self.overtimeRate = overtimeRate
        self.overtimeByDay = overtimeByDay
        self.overtimeDayWage = overtimeDayWage
        self.unitName = unitName
        self.quantityUnit = quantityUnit
        self.createdAt = createdAt
    }

    /// 实际用于记账的加班小时单价（按工天算时自动折算成每小时）
    func effectiveOvertimeRate(standardHours: Double) -> Double {
        if overtimeByDay == true {
            let dayWage = max(0, overtimeDayWage ?? 0)
            return dayWage / max(standardHours, 1)
        }
        return max(0, overtimeRate)
    }

    var overtimeDisplayText: String {
        if overtimeByDay == true {
            return "加班 \(Fmt.money(max(0, overtimeDayWage ?? 0)))元/个工"
        }
        return "加班 \(Fmt.money(overtimeRate))元/小时"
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
    /// 这一笔的补助金额（额外补贴，计入总工钱）
    var subsidyAmount: Double? = nil
    /// 记账时的每天标准工时快照（旧记录没有就按当前设置折算）
    var standardHours: Double? = nil

    var note: String = ""
    /// 照片文件名（存在本机 Application Support/JiGong/Photos 下）
    var photos: [String] = []
    var createdAt: Date = Date()

    /// 上班折算的工数（选小时时按 8 小时 = 1 个工）
    func workDays(standardHours: Double = 8) -> Double {
        if kind != .point || isRest { return 0 }
        if byHour {
            let standard = max(self.standardHours ?? standardHours, 1)
            return workHours / standard
        }
        return days
    }

    /// 补助金额（保证不为负）
    var subsidy: Double { max(0, subsidyAmount ?? 0) }

    /// 重新计算工钱（手动改过金额就按手动金额，再加补助；否则按标准自动计算）
    func recalculated(standardHours: Double = 8) -> WorkRecord {
        var r = self
        let extra = (subsidy * 100).rounded() / 100
        if let manual = manualAmount {
            r.amount = (((max(0, manual)) + extra) * 100).rounded() / 100
            return r
        }
        switch kind {
        case .point:
            if isRest {
                r.amount = extra
            } else {
                let normal = r.workDays(standardHours: standardHours) * r.dayWage
                let overtime = r.overtimeHours * r.overtimeRate
                r.amount = ((normal + overtime + extra) * 100).rounded() / 100
            }
        case .lump:
            r.amount = ((r.lumpAmount + extra) * 100).rounded() / 100
        case .quantity:
            r.amount = ((r.quantity * r.unitPrice + extra) * 100).rounded() / 100
        }
        return r
    }

    /// 列表里的一行说明，例如“点工 · 1个工 · 加班2时”
    var detailText: String {
        switch kind {
        case .point:
            if isRest {
                return subsidy > 0 ? "休息 · 补助 \(Fmt.money(subsidy)) 元" : "休息"
            }
            var parts: [String] = []
            if byHour {
                parts.append("上班 \(Fmt.hours(workHours)) 小时")
            } else {
                parts.append("上班 \(Fmt.days(days)) 个工")
            }
            if dayPart != .full { parts.append(dayPart.rawValue) }
            if overtimeHours > 0 { parts.append("加班 \(Fmt.hours(overtimeHours)) 小时") }
            if subsidy > 0 { parts.append("补助 \(Fmt.money(subsidy)) 元") }
            return parts.joined(separator: " · ")
        case .lump:
            let base = "包工 \(Fmt.money(lumpAmount)) 元"
            return subsidy > 0 ? "\(base) · 补助 \(Fmt.money(subsidy)) 元" : base
        case .quantity:
            let base = "工量 \(Fmt.days(quantity))\(unitName) × \(Fmt.money(unitPrice)) 元"
            return subsidy > 0 ? "\(base) · 补助 \(Fmt.money(subsidy)) 元" : base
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
