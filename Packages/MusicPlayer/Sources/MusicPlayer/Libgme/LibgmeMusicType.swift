enum LibgmeMusicType {
    case ay
    case gbs
    case gym
    case hes
    case kss
    case nsf
    case sap
    case spc
    case vgm

    init(format: LibgmeMusicFormat) {
        switch format {
        case .ay:  self = .ay
        case .gbs: self = .gbs
        case .gym: self = .gym
        case .hes: self = .hes
        case .kss: self = .kss
        case .nsf: self = .nsf
        case .sap: self = .sap
        case .spc: self = .spc
        case .vgm: self = .vgm
        }
    }
}
