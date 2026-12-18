(function() {
  const WS_URL = 'ws://' + window.location.host;
  let ws = null;
  let eventQueue = [];

  function titleCase(s) {
    return String(s || '').replace(/(^|[-_\s])(\w)/g, (_, sep, c) => (sep ? ' ' : '') + c.toUpperCase()).trim();
  }

  // Pure: turn the current set of selected elements into an indicator string.
  // groups: array of { group: string|null, label: string }
  function computeSelectionSummary(groups) {
    if (!groups || groups.length === 0) return '';
    const grouped = groups.filter(g => g.group != null);
    if (grouped.length === 0) {
      return groups.length === 1 ? groups[0].label + ' selected' : groups.length + ' selected';
    }
    const order = [];
    const byGroup = new Map();
    for (const g of grouped) {
      if (!byGroup.has(g.group)) order.push(g.group);
      byGroup.set(g.group, g.label); // last wins
    }
    return order.map(k => titleCase(k) + ': ' + byGroup.get(k)).join(' · ');
  }

  function connect() {
    ws = new WebSocket(WS_URL);

    ws.onopen = () => {
      eventQueue.forEach(e => ws.send(JSON.stringify(e)));
      eventQueue = [];
    };

    ws.onmessage = (msg) => {
      const data = JSON.parse(msg.data);
      if (data.type === 'reload') {
        window.location.reload();
      }
    };

    ws.onclose = () => {
      setTimeout(connect, 1000);
    };
  }

  function sendEvent(event) {
    event.timestamp = Date.now();
    if (ws && ws.readyState === WebSocket.OPEN) {
      ws.send(JSON.stringify(event));
    } else {
      eventQueue.push(event);
    }
  }

  // Capture clicks on choice elements
  document.addEventListener('click', (e) => {
    const target = e.target.closest('[data-choice]');
    if (!target) return;

    sendEvent({
      type: 'click',
      text: target.textContent.trim(),
      choice: target.dataset.choice,
      id: target.id || null
    });

    // Update indicator bar (defer so toggleSelect runs first)
    setTimeout(() => {
      const indicator = document.getElementById('indicator-text');
      if (!indicator) return;
      const selectedEls = Array.from(document.querySelectorAll('.selected'));
      const groups = selectedEls.map(s => ({
        group: s.dataset.group != null ? s.dataset.group : null,
        label: (s.querySelector('h3, .content h3, .card-body h3')?.textContent
                || s.dataset.label || s.dataset.choice || s.textContent || '').trim()
      }));
      const summary = computeSelectionSummary(groups);
      if (!summary) {
        indicator.textContent = 'Click an option above, then return to the terminal';
      } else {
        indicator.innerHTML = '<span class="selected-text">' + summary + '</span> — return to terminal to continue';
      }
    }, 0);
  });

  // Selection tracking
  window.selectedChoice = null;

  window.toggleSelect = function(el) {
    const group = el.dataset ? el.dataset.group : null;
    if (group) {
      // single-select within this group across the whole screen (mix-and-match)
      document.querySelectorAll('[data-group="' + group + '"]').forEach(o => o.classList.remove('selected'));
      el.classList.add('selected');
    } else {
      const container = el.closest('.options') || el.closest('.cards') || el.closest('.gallery');
      const multi = container && container.dataset.multiselect !== undefined;
      if (container && !multi) {
        container.querySelectorAll('.option, .card, .gallery-item').forEach(o => o.classList.remove('selected'));
      }
      if (multi) {
        el.classList.toggle('selected');
      } else {
        el.classList.add('selected');
      }
    }
    window.selectedChoice = el.dataset.choice;
  };

  // Expose API
  window.brandy = {
    send: sendEvent,
    choice: (value, metadata = {}) => sendEvent({ type: 'choice', value, ...metadata }),
    computeSelectionSummary
  };

  // Read a hidden phase marker in the content fragment and reflect it in the header stepper.
  function applyPhaseMarker() {
    const stepper = document.getElementById('phase-stepper');
    if (!stepper) return;
    stepper.querySelectorAll('.step').forEach(s => s.classList.remove('active'));
    const modeEl = document.getElementById('phase-mode');
    if (modeEl) modeEl.textContent = '';
    const marker = document.querySelector('[data-phase-marker]');
    if (!marker) return;
    const phase = marker.dataset.phase;
    const mode = marker.dataset.mode;
    if (phase) {
      const step = stepper.querySelector('.step[data-step="' + phase + '"]');
      if (step) step.classList.add('active');
    }
    if (mode && modeEl) modeEl.textContent = mode;
  }
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', applyPhaseMarker);
  } else {
    applyPhaseMarker();
  }

  connect();
})();
