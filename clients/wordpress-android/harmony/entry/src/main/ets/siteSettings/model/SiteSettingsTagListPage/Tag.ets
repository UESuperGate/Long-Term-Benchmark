export class Tag {
  id: number;
  name: string;
  description: string;
  count: number;

  constructor(id: number, name: string, description: string = '', count: number = 0) {
    this.id = id;
    this.name = name;
    this.description = description;
    this.count = count;
  }
}