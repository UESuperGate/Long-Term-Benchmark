import { SpaceRoom } from '../../../components/SpaceRoomItemView/SpaceRoomItemViewModels'
import { MatrixUser } from '../../../components/SpaceHeaderView/SpaceHeaderViewModels'

export interface SpaceParams {
  roomId?: string
  name?: string
  topic?: string
  avatarUrl?: string
  alias?: string
  heroes?: MatrixUser[]
  members?: number
  isPublic?: boolean
  children?: SpaceRoom[]
  canEdit?: boolean
  canAccessSettings?: boolean
  hideInvitesAvatar?: boolean
  seenInvites?: string[]
  keepPaging?: boolean
  joinErrors?: string[]
  removalErrors?: string[]
}
