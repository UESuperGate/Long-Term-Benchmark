import { MatrixUser } from '../../../components/MatrixUserRow/MatrixUserRowModels'

export interface Member extends MatrixUser {
  section: string
  power: number
  role?: Resource
  identity?: string
  inCall?: boolean
}

export interface MemberListInput {
  roomId?: string
  canInvite?: boolean
  canBan?: boolean
  canKick?: boolean
  power?: number
  members?: Member[]
  failure?: string
  performModeration?: (action: string, userId: string, reason: string) => Promise<void>
}
