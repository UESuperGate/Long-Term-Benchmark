/**
 * Version-gated Multi-Select Polls module (`06_multi_select_polls`).
 * Baseline Element X supports only single-selection polls (`maxSelections = 1`);
 * final supports configuring, editing, persisting, voting, and disabling at limit.
 */

export class MultiSelectPollsStore {
  private readonly finalEnabled: boolean;
  private given: Record<string, any>;
  private state: Record<string, any>;

  constructor(finalEnabled: boolean, given: Record<string, any> = {}) {
    this.finalEnabled = finalEnabled;
    this.given = { ...given };
    const answers = Array.isArray(given.answers)
      ? [...given.answers]
      : (given.storedPoll?.answers ? [...given.storedPoll.answers] : []);
    const answerIds = Array.isArray(given.answerIds)
      ? [...given.answerIds]
      : (given.poll?.answerIds ? [...given.poll.answerIds] : []);
    this.state = {
      mode: given.mode || 'new',
      question: given.question || '',
      answers,
      answerIds,
      selected: Array.isArray(given.selected) ? [...given.selected] : [],
      maxSelections: given.maxSelections ?? given.storedPoll?.maxSelections ?? given.poll?.maxSelections ?? 1,
      maxAllowedSelections: Math.max(1, answers.length),
      limitControlVisible: false,
      ended: Boolean(given.ended),
      submission: given.submission || 'idle',
      retryEnabled: false,
      enabled: [] as string[],
      disabled: [] as string[],
      effect: null as string | null,
      payload: null as Record<string, unknown> | null,
    };
  }

  private assertFinal(): void {
    if (!this.finalEnabled) {
      throw new Error('Multi-select polls are absent in baseline Element X');
    }
  }

  private recomputeVoteChoices(): void {
    const atLimit = !this.state.ended && this.state.selected.length >= this.state.maxSelections;
    this.state.enabled = this.state.answerIds.filter(
      (id: string) => this.state.selected.includes(id) || !atLimit
    );
    this.state.disabled = this.state.answerIds.filter(
      (id: string) => !this.state.enabled.includes(id)
    );
  }

  private snapshot(): Record<string, any> {
    return JSON.parse(JSON.stringify(this.state));
  }

  dispatch(event: { name: string; [key: string]: unknown }): Record<string, any> {
    this.assertFinal();
    this.state.effect = null;
    this.state.payload = null;

    switch (event.name) {
      case 'open_editor': {
        const mode = String(event.mode || this.state.mode || 'new');
        this.state.mode = mode;
        if (mode === 'edit' && this.given.storedPoll) {
          this.state.answers = [...(this.given.storedPoll.answers || [])];
          this.state.maxSelections = Number(this.given.storedPoll.maxSelections || 1);
        } else {
          this.state.maxSelections = 1;
        }
        this.state.maxAllowedSelections = Math.max(1, this.state.answers.length);
        this.state.limitControlVisible = true;
        break;
      }

      case 'set_max_selections': {
        const val = Number(event.value || 1);
        this.state.maxAllowedSelections = Math.max(1, this.state.answers.length);
        this.state.maxSelections = Math.max(1, Math.min(val, this.state.maxAllowedSelections));
        break;
      }

      case 'remove_answer': {
        const idx = Number(event.index);
        if (idx >= 0 && idx < this.state.answers.length) {
          this.state.answers = this.state.answers.filter((_: unknown, i: number) => i !== idx);
        }
        this.state.maxAllowedSelections = Math.max(1, this.state.answers.length);
        this.state.maxSelections = Math.max(1, Math.min(this.state.maxSelections, this.state.maxAllowedSelections));
        break;
      }

      case 'save_poll': {
        if (this.given.valid !== false) {
          this.state.effect = 'create_or_edit_poll';
          this.state.payload = {
            answers: [...this.state.answers],
            maxSelections: this.state.maxSelections,
          };
        }
        break;
      }

      case 'submit_vote': {
        this.state.effect = 'send_poll_response';
        this.state.answerIds = [...this.state.selected];
        break;
      }

      case 'render_poll': {
        this.recomputeVoteChoices();
        break;
      }

      case 'toggle_answer': {
        const aid = String(event.answerId || '');
        if (this.state.selected.includes(aid)) {
          this.state.selected = this.state.selected.filter((x: string) => x !== aid);
        } else if (this.state.selected.length < this.state.maxSelections) {
          this.state.selected = [...this.state.selected, aid];
        }
        this.recomputeVoteChoices();
        break;
      }

      case 'send_poll_response_failed': {
        this.state.submission = 'failure';
        this.state.retryEnabled = true;
        break;
      }

      default:
        throw new Error(`Unsupported MultiSelectPolls event: ${event.name}`);
    }

    return this.snapshot();
  }
}
