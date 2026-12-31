export function formatChatHistoryForTicket(
  startMessage: string,
  questionLabel: string,
  answerLabel: string,
  historyJson: string
): string {
  let description = startMessage;
  try {
    const rounds = JSON.parse(historyJson) as string[][];
    for (let i = 0; i < rounds.length; i++) {
      const round = rounds[i];
      const q = round.length > 0 ? round[0] : '';
      const a = round.length > 1 ? round[1] : '';
      description = `${description}\n>\n${questionLabel}\n>\n${q}\n>\n${answerLabel}\n>\n${a}`;
    }
  } catch (_e) {
    return description;
  }
  return description;
}