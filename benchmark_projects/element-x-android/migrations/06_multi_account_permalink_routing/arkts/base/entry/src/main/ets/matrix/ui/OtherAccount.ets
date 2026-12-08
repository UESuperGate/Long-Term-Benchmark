/*
 * ArkTS port of libraries/matrixui/components/switchaccount/OtherAccount.
 */
import { MatrixUser } from '../MatrixApi';

export class OtherAccount {
  user: MatrixUser;
  unreadCount: number;

  constructor(user: MatrixUser, unreadCount: number = 0) {
    this.user = user;
    this.unreadCount = unreadCount;
  }
}
