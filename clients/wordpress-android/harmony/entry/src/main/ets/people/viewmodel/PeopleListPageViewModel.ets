import { PeopleListPerson } from '../model/PeopleListPage/PeopleListPerson'

export class PeopleListPageViewModel {
  key(person: PeopleListPerson): string {
    return [person.id, person.displayName, person.username, person.role, person.avatarUrl, person.subscribedText].join('|')
  }
}
