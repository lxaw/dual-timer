/* A deadline-based clock: interval callbacks only draw the current state. */
(function (root) {
  class IntervalTimer {
    constructor(now = () => Date.now()) {
      this.now = now;
      this.reset({ work: 1500, rest: 300, rounds: 4 });
    }
    reset(config = this.config) {
      this.config = { ...config };
      this.phaseIndex = 0;
      this.remaining = config.work * 1000;
      this.state = 'ready';
      this.deadline = null;
    }
    get phase() { return this.phaseIndex % 2 === 0 ? 'work' : 'rest'; }
    get round() { return Math.min(this.config.rounds, Math.floor(this.phaseIndex / 2) + 1); }
    get duration() { return this.config[this.phase] * 1000; }
    start() {
      if (this.state === 'complete') this.reset();
      if (this.state === 'running') return;
      this.deadline = this.now() + this.remaining;
      this.state = 'running';
    }
    pause() {
      if (this.state !== 'running') return;
      this.tick();
      if (this.state === 'complete') return;
      this.state = 'paused';
      this.deadline = null;
    }
    advance() {
      this.phaseIndex++;
      if (this.phaseIndex >= this.config.rounds * 2) {
        this.phaseIndex = this.config.rounds * 2 - 1;
        this.state = 'complete';
        this.remaining = 0;
        this.deadline = null;
        return false;
      }
      this.remaining = this.duration;
      return true;
    }
    tick() {
      if (this.state !== 'running') return false;
      const now = this.now();
      let changed = false;
      while (now >= this.deadline && this.state === 'running') {
        const previousDeadline = this.deadline;
        changed = true;
        if (this.advance()) this.deadline = previousDeadline + this.duration;
      }
      if (this.state === 'running') this.remaining = Math.max(0, this.deadline - now);
      return changed;
    }
    skip() {
      if (this.state !== 'running' && this.state !== 'paused') return;
      if (this.advance() && this.state === 'running') this.deadline = this.now() + this.duration;
    }
  }
  root.IntervalTimer = IntervalTimer;
})(globalThis);
