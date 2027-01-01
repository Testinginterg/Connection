(() => {
  'use strict';
  const $ = selector => document.querySelector(selector);
  const main = $('#content'), status = $('#status'), back = $('#back');
  const tabs = document.querySelectorAll('[data-tab]');
  const activity = $('#activity');
  const list = x => Array.isArray(x) ? x : [];
  const title = s => s ? s[0].toUpperCase() + s.slice(1) : '';
  const score = x => Math.max(0, Math.min(100, Number(x) || 0));
  let polling = false, active = true, firstRead = true;
  let tab = 'discover', selected = null, section = 'chat', external = null;
  let statusOwner = null, initial = true, session = 0, launching = true;
  let state = null, profile = null, revision = 0, writing = false, ticker;

  // PhoneKit owns the controller marker. Its observer chooses [autofocus]
  // after a control is detached. Calling HTMLElement.focus() alone would leave
  // the SDK's private selection pointing at the old button.
  const selectionKeys = new WeakMap();
  let kitSelection = null, threadUi = null, releaseFocus = null;
  phone.on('focus', el => {
    kitSelection = el;
    if (releaseFocus) releaseFocus();
  });
  function findIn(parent, test) {
    for (const el of parent.children) {
      if (test(el)) return el;
      const nested = findIn(el,test);
      if (nested) return nested;
    }
  }
  function preferOnce(el) {
    if (releaseFocus) releaseFocus();
    const fallback = findIn(main,b => b.getAttribute?.('autofocus') != null);
    if (!el || fallback === el || el.disabled || el.hidden) return;
    const rect = el.getBoundingClientRect?.();
    if (rect && (!rect.width || !rect.height)) return;
    fallback?.removeAttribute('autofocus');
    el.setAttribute('autofocus','');
    releaseFocus = () => {
      releaseFocus = null;
      el.removeAttribute('autofocus');
      if (fallback && main.contains(fallback)) fallback.setAttribute('autofocus','');
    };
  }
  function choiceSet(x) {
    const d = x.dialogue;
    if (!d) return JSON.stringify([x.branches,x.suggestions]);
    const t = d.active;
    const ticket = v => v && [v.id,v.label,v.hint,v.tone];
    return JSON.stringify([t && [t.id,t.label,t.turn,t.total,t.cue],ticket(d.exit),
      list(t ? d.choices : d.topics).map(ticket)]);
  }
  function carryPage(c, next) {
    if (!c || c.id !== next.id || choiceSet(c) !== choiceSet(next)) return false;
    if (c.dialogue && next.dialogue) dialoguePage.set(next.dialogue,dialoguePage.get(c.dialogue)||0);
    else legacyPage.set(next,legacyPage.get(c)||0);
    return true;
  }
  // Capture the selection when the reply arrives. The player may have moved
  // several times while the game was preparing a profile.
  function repaint() {
    const key = kitSelection && main.contains(kitSelection) && !kitSelection.disabled
      ? selectionKeys.get(kitSelection) : null;
    const top = main.scrollTop;
    const expanded = !!dismissReader;
    const log = threadUi?.log;
    const offset = log && log.scrollTop < log.scrollHeight-log.clientHeight-1 ? log.scrollTop : null;
    draw();
    if (threadUi) {
      if (expanded && threadUi.expand) threadUi.expand();
      if (offset != null) {
        threadUi.log.scrollTop = offset;
        threadUi.syncPages();
      }
    }
    main.scrollTop = top;
    if (key) {
      const target = findIn(main,el => selectionKeys.get(el) === key);
      if (target) preferOnce(target);
    }
  }

  function node(tag, cls, text) {
    const n = document.createElement(tag);
    if (cls) n.className = cls;
    if (text != null) n.textContent = text;
    return n;
  }
  function button(label, fn, cls = '', disabled = false) {
    const b = node('button', cls, label);
    b.disabled = disabled;
    if (label) selectionKeys.set(b,'button/' + label);
    b.onclick = () => { if (active && !b.disabled && main.contains(b)) fn(); };
    return b;
  }
  function action(label, fn, args, cls = '', disabled = false) {
    const b = button(label, () => request(fn, ...args), cls, disabled || writing);
    b.dataset.action = fn;
    selectionKeys.set(b,JSON.stringify([fn,label,args]));
    return b;
  }
  function points(c) {
    const p = node('progress');
    p.max = 100;
    p.value = score(Number.isFinite(c.dialogue?.percent) ? c.dialogue.percent : c.points);
    p.setAttribute('aria-label', 'Relationship points');
    return p;
  }
  function photoURL(c) {
    const src = c.photo;
    if (typeof src !== 'string' || src.length > 1600000) return '';
    if (/^data:image\/(?:png|jpe?g|webp);base64,[a-z0-9+/]+=*$/i.test(src)) return src;
    return /^(?:\.\/)?(?:[a-z0-9_-]+\/)*[a-z0-9_-]+\.(?:png|jpe?g|webp)$/i.test(src) ? src : '';
  }
  function initials(c, hero = false) {
    const name = String(c.name || '?');
    const badge = node('span', hero ? 'portrait' : 'avatar');
    const seed = String(c.id || '') + name;
    badge.style.setProperty?.('--hue', String([...seed].reduce((a,b) => (a * 31 + b.charCodeAt(0)) % 360, 252)));
    badge.append(node('span', 'monogram', name.split(/\s+/).map(s => s[0]).join('').slice(0, 2)));
    const src = photoURL(c);
    let mark;
    function render(imageURL, generated) {
      const img = node('img');
      img.alt = '';
      img.draggable = false;
      img.hidden = true;
      img.onload = () => {
        img.hidden = false;
        if (hero && (generated || c.photoExact !== true)) {
          if (!mark) {
            mark = node('span', 'remaining');
            mark.style.left = '12px';
            mark.style.right = 'auto';
            mark.style.zIndex = '1';
            badge.append(mark);
          }
          mark.hidden = false;
          mark.textContent = generated ? 'Avatar' : 'Model preview';
        }
      };
      img.onerror = () => {
        img.hidden = true;
        if (mark) mark.hidden = true;
        img.onerror = null;
        if (!generated) avatar();
      };
      badge.append(img);
      img.src = imageURL;
    }
    function avatar() {
      if (typeof window.connectionAvatar !== 'function') return;
      try {
        const generated = window.connectionAvatar(c);
        if (typeof generated === 'string' && /^data:image\/svg\+xml[,;]/i.test(generated)) render(generated, true);
      } catch (_) { /* Initials stay visible when the local avatar is unavailable. */ }
    }
    if (src) render(src, false);
    else avatar();
    return badge;
  }

  function openThread(id) {
    shelf = null;
    selected = id;
    tab = 'contacts';
    section = 'chat';
    profile = null;
  }
  function fit(c) {
    return typeof c.affinity === 'number' ? 'Style fit ' + score(c.affinity) + '%' : '';
  }
  const plansLabel = kind => kind === 'drive' ? 'Drive' : 'Hangout';

  // Only a server-confirmed participant id owns an active hangout.
  // Deck/activity strings describe interests, not live sessions.
  function running() {
    const a = state && state.activity;
    return a && typeof a === 'object' && a.id && a.phase !== 'ended' ? a : null;
  }
  function canRegroup(a, id) {
    return !!a && a.checking !== true && a.id === id && (a.kind === 'hangout' || a.kind === 'drive') &&
      typeof a.relaxed === 'boolean' && !['boarding', 'riding', 'driving', 'leaving', 'ended'].includes(a.phase);
  }
  function leisureLabel(a) {
    return a.relaxed === true && typeof a.leisure === 'string' && a.leisure.trim()
      ? a.leisure.trim().slice(0, 48) : '';
  }
  function phaseLabel(a) {
    const p = a.phase;
    if (canRegroup(a, a.id) && a.relaxed && !['separated', 'joining', 'following', 'no_seat'].includes(p)) {
      return leisureLabel(a) || 'Mingling nearby';
    }
    const labels = {joining:'Joining', following:'Joining', together:'Hanging out', boarding:'Getting in',
      no_seat:'No seat', riding:'In vehicle', leaving:'Getting out', separated:'Catching up',
      waiting:'Waiting', suspended:'Paused'};
    return p === 'together' && a.kind === 'drive' ? 'Ready to ride' : labels[p] || (a.kind === 'drive' ? 'Drive started' : 'Hanging out');
  }
  const dateOf = a => a && a.id && a.phase !== 'ended' && a.date &&
    typeof a.date === 'object' && !Array.isArray(a.date) ? a.date : null;
  const dateState = d => d.completed === true ? 'Date complete' : 'On a date';
  const cleanText = value => typeof value === 'string' ? value.trim() : '';
  function planSummary(c) {
    const a = running();
    if (a && a.id === c.id) return dateOf(a) ? dateState(a.date) : phaseLabel(a);
    if (c.plan && c.meeting) {
      const m = c.meeting;
      const label = m.date ? 'Date' : plansLabel(c.plan);
      if (m.expired) return label + ' missed';
      const when = m.hold ? label + ' · Open' : [label, m.open ? 'Now' : m.day, m.time].filter(Boolean).join(' ');
      return section === 'plans' ? when : [when,cleanText(m.place)].filter(Boolean).join(' / ');
    }
    if (c.plan) return plansLabel(c.plan) + ' planned';
    return c.planPending ? 'Invitation pending' : '';
  }
  function hasCompanionStatus(a) {
    return section === 'plans' && a && a.id === selected && (a.checking === true || !!cleanText(a.companion));
  }
  function waitCommand(a,c) {
    if (!a || a.checking === true || a.id !== c.id || !cleanText(a.token) || a.canWait !== true ||
        typeof a.waiting !== 'boolean' || c.danceActive === true) return null;
    return a.waiting ? 'resume' : 'wait';
  }
  // A request is distinct from a confirmed hold. Only the coordinator can
  // advance it. Let the player cancel or release even when a new offer is blocked.
  function handAction(a,c) {
    if (!a || a.id !== c.id || !cleanText(a.token)) return null;
    if (a.handState === 'invited') return {label:'Cancel request',verb:'release',hint:'Request pending'};
    if (a.handState === 'holding') return {label:'Let go',verb:'release',hint:'Holding hands'};
    if (a.handState !== 'off' || (a.kind !== 'hangout' && !dateOf(a))) return null;
    const ready = a.canHold === true && a.checking !== true && c.danceActive !== true;
    return {label:'Hold hands',verb:ready ? 'hold' : null,hint:ready ? 'Offer your hand' : 'Unavailable right now'};
  }
  function validCompanionAction(a,c,verb) {
    if (verb === 'hold' || verb === 'release') return handAction(a,c)?.verb === verb;
    return (verb === 'wait' || verb === 'resume') && waitCommand(a,c) === verb;
  }
  function handPanel(c,a) {
    const item = handAction(a,c);
    if (!item) return;
    const token = a.token, stage = a.handState;
    const panel = node('div','companionControl handControl');
    panel.setAttribute('role','group');
    panel.setAttribute('aria-label','Handholding');
    const line = node('span','companionStatus handStatus');
    line.setAttribute('id','handStatus');
    line.setAttribute('role','status');
    line.setAttribute('aria-atomic','true');
    const control = action(item.label,'companion',[c.id,token,item.verb || 'hold'],'',!item.verb);
    control.setAttribute('aria-describedby','handStatus');
    const send = control.onclick;
    control.onclick = () => {
      const current = running();
      if (!item.verb || section !== 'plans' || profile !== c || selected !== c.id || !main.contains(control) ||
          current?.token !== token || current.handState !== stage || !validCompanionAction(current,c,item.verb)) return;
      send();
    };
    panel.append(line,control);
    main.append(panel);
    function paint(current) {
      const text = cleanText(current.handHint) || item.hint;
      if (line.textContent !== text) line.textContent = text;
      if (status.textContent === text) status.textContent = '';
    }
    paint(a);
    return paint;
  }
  function companionPanel(c,a) {
    const paintHand = handPanel(c,a);
    const command = waitCommand(a,c);
    if (!command && !hasCompanionStatus(a)) return paintHand;
    const panel = node('div','companionControl');
    const label = node('span','companionStatus');
    label.setAttribute('role','status');
    panel.append(label);
    if (command) {
      const token = a.token;
      const toggle = action(command === 'wait' ? 'Wait here' : 'Come along',
        'companion',[c.id,token,command]);
      const send = toggle.onclick;
      toggle.onclick = () => {
        const now = running();
        if (section !== 'plans' || selected !== c.id || profile !== c || !main.contains(toggle) ||
            now?.token !== token || waitCommand(now,c) !== command) return;
        send();
      };
      panel.append(toggle);
    }
    main.append(panel);
    function paint(current) {
      if (paintHand) paintHand(current);
      const text = current.checking === true ? 'Checking companion' : cleanText(current.companion);
      label.hidden = !text || text === cleanText(current.date?.status) ||
        (current.date && text === dateState(current.date)) || false;
      panel.hidden = label.hidden && !command;
      if (label.textContent !== text) label.textContent = text;
      if (text && status.textContent === text) status.textContent = '';
    }
    paint(a);
    return paint;
  }
  function activityLine(a) {
    if (a.checking === true) return (a.name || 'Companion') + ' / Paused';
    if (dateOf(a)) return (a.name || 'Companion') + ' / ' + dateState(a.date);
    const progress = Math.max(0,Math.min(30,Math.floor(Number(a.progress) || 0)));
    return (a.name || 'Companion') + ' / ' + (hasCompanionStatus(a) ? '' : phaseLabel(a) + ' / ') +
      (a.awarded ? 'Reward earned' : progress + ' of 30 s');
  }
  function sessionHint(a) {
    if (a.checking === true) return 'Stay nearby and close the phone while your companion rejoins.';
    if (a.waiting === true) return 'Your companion will stay here until you return.';
    if (a.phase === 'boarding') return 'Stay parked until your companion is seated.';
    if (a.phase === 'riding' || a.phase === 'driving') return 'Close the phone to continue driving together.';
    if (a.phase === 'leaving') return 'Keep the vehicle stopped until your companion is out.';
    if (a.phase === 'separated') return 'Close the phone and move closer to your companion.';
    if (a.phase === 'no_seat') return 'Use a vehicle with a free passenger seat.';
    if (a.phase === 'suspended') return 'Your activity is paused. Return to the game to continue.';
    if (a.phase === 'waiting') return 'Close the phone and give them time to catch up.';
    if (a.phase === 'joining' || a.phase === 'following') return 'Close the phone and stay nearby while they join you.';
    if (a.kind === 'drive') return 'Close the phone and use a vehicle with a free passenger seat.';
    return 'Close the phone to continue hanging out.';
  }

  function testOuting(c,a) {
    return (state?.developer === true || c?.outingInvites === true) && a && a.id === c?.id && (a.kind === 'hangout' || !!dateOf(a));
  }
  function privateReason(c) {
    const a = running();
    if (a) {
      if (!testOuting(c,a)) return 'Finish your current activity first.';
      if (a.handState === 'invited' || a.handState === 'holding')
        return cleanText(c.testInviteHint) || 'Cancel the hand request or let go first.';
      if (!cleanText(a.token) || c.testInviteToken !== a.token || a.phase !== 'together' ||
          a.checking || a.waiting || !c.nearby)
        return cleanText(c.testInviteHint) || 'Stand together on foot to invite them.';
    }
    if (!c || !c.canInvite || !c.nearby || c.danceActive) return 'Meet in person after completing a date.';
    if (c.privateBlock) return c.privateBlock;
    if (c.dialogue?.active || waiting(c) || c.pendingCount > 0) return 'Finish your conversation before inviting them.';
    if (c.clockReady === false || c.readyAt > Date.now()) return 'Wait before texting again.';
    return '';
  }
  // The coordinator issues a test token for one eligible outing only. Keep it
  // bound to the rendered controls, even if the same contact starts a new date.
  function testInvitations(c,a) {
    if (!testOuting(c,a)) return () => 0;
    const panel = node('div','companion');
    const args = [c.id,a.token];
    const invite = action('Private invitation','invite',args,'wide',true);
    const unlock = cleanText(c.unlock);
    const special = unlock && action('Ask for ' + unlock,'special',args,'wide',true);
    const hint = node('p','muted');
    hint.setAttribute('role','status');
    panel.append(node('b','',state?.developer ? 'Test invitations' : 'Time alone'),hint,invite);
    if (special) panel.append(special);
    main.append(panel);
    return () => {
      const reason = privateReason(c);
      invite.disabled = writing || !!reason;
      if (special) special.disabled = invite.disabled;
      if (hint.textContent !== reason) hint.textContent = reason;
      hint.hidden = !reason;
      return Math.max(0, Math.ceil((c.readyAt - Date.now()) / 1000));
    };
  }
  // Each new view supersedes outstanding reads. Never retry a write on timeout.
  async function request(fn, ...args) {
    if (!active || writing) return;
    if (fn === 'invite' || fn === 'special') {
      const a = running();
      if (selected !== args[0] || profile?.id !== args[0] || privateReason(profile) ||
          (a ? args[1] !== a.token : args.length !== 1) ||
          (fn === 'special' && !cleanText(profile.unlock))) return;
    }
    if ((fn==='developer' || fn==='garment' || fn==='style') && (selected || tab!=='settings' ||
        section!=='chat' || (fn==='developer' ? args[1]!==state?.contactVersion : args[1]!==state?.outfit?.revision))) return;
    if (fn === 'companion' && (section !== 'plans' || !profile || selected !== args[0] ||
        running()?.token !== args[1] || !validCompanionAction(running(),profile,args[2]))) return;
    if (fn === 'regroup' && (section !== 'plans' || selected !== args[0] || !canRegroup(running(), selected))) return;
    const lifetime = session;
    const token = ++revision;
    const opening = firstRead && fn === 'state' && launching && !state;
    if (opening) firstRead = false;
    const removing = fn === 'deleteContact' || fn === 'deleteAll';
    if (fn === 'state' && managing()) review = null;
    const mutation = fn !== 'state' && fn !== 'profile';
    if (mutation) {
      writing = true;
      clearInterval(ticker);
      main.querySelectorAll('[data-action]').forEach(b => { b.disabled = true; });
    }
    status.textContent = removing ? 'Removing contacts...' : fn === 'date' ? 'Updating date...' : fn === 'route' ? 'Setting waypoint...' : fn === 'regroup'
      ? 'Updating hangout...' : mutation ? 'Sending...' : 'Updating...';
    try {
      let result;
      if (opening) {
        // PhoneKit can open before the game script is ready. Only the launch
        // read can repeat. Refresh, navigation and close supersede this loop.
        for (const delay of [0, 500, 1500]) {
          if (delay) {
            status.textContent = 'Waiting for Connection…';
            await new Promise(resolve => setTimeout(resolve, delay));
            if (!active || session !== lifetime || token !== revision) return;
          }
          try { result = await phone.call('connection.state'); }
          catch (_) { result = null; }
          if (!active || session !== lifetime || token !== revision) return;
          if (result && typeof result === 'object' && !Array.isArray(result)) break;
          result = null;
        }
      } else result = await phone.call('connection.' + fn, ...args);
      if (token !== revision) return;
      if (fn === 'profile') {
        if (!result || result.id !== selected || !result.name) throw Error('Missing contact');
        updateRow(result);
        const next = { ...result, readyAt: Date.now() + 1000 * (Number(result.secondsUntilText) || 0) };
        const updating = profile && profile.id === next.id;
        if (updating && profile.dialogue && !textReview?.sent) carryPage(profile,next);
        profile = next;
        if (updating) repaint();
        else draw();
        return;
      }
      if (!result || typeof result !== 'object') throw Error('Missing state');
      if (removing) {
        if (!Number.isInteger(result.removedCount) || result.removedCount < 0) throw Error('Missing deletion result');
        if (!result.status) result.status = result.removedCount === 0 ? 'No contacts removed.'
          : result.removedCount === 1 ? 'Contact removed.' : result.removedCount + ' contacts removed.';
      }
      const has = id => typeof id === 'string' && list(result.contacts).some(c => c.id === id);
      const matched = fn === 'swipe' && args[1] === true && has(args[0]) &&
        !list(state && state.contacts).some(c => c.id === args[0]);
      if (matched) openThread(args[0]);
      // Only a launch may consume a native handoff. A normal refresh must
      // never reopen a thread the player just left, or leave the library.
      if (fn === 'state' && launching) {
        launching = false;
        const target = has(external) ? external : result.openContact;
        external = null;
        if (has(target)) openThread(target);
      }
      if (fn === 'startPlan' || (fn === 'activity' && result.activity?.id === selected && result.activity.phase !== 'ended')) section = 'plans';
      else if (['activity', 'cancelPlan', 'ask', 'invite'].includes(fn)) section = 'chat';
      if (mutation || !state || result.status !== state.status) statusOwner = selected;
      if (state?.developer!==result.developer) {
        reviewing=false; garment=review=null;
        celebrated.clear();
      }
      state = result;
      if (fn === 'backend') {
        // OStim reports asynchronously. Read once without issuing a second check.
        setTimeout(() => {
          if (token === revision && tab === 'settings') request('state');
        }, 600);
      }
    } catch (_) {
      if (token === revision) {
        if (mutation) writing = false;
        if (removing) state = {...state,contactVersion:null};
        if (selected) profile = null;
        draw();
        if (selected) main.replaceChildren(node('p', 'muted', 'Conversation unavailable.'));
        status.textContent = mutation
          ? 'No confirmation. Refresh before trying again.'
          : fn === 'state' && !state ? 'Connection unavailable. Select Refresh or reload the mod.'
          : 'Could not update. Select Refresh to try again.';
      }
      return;
    } finally {
      if (mutation && lifetime === session) {
        writing = false;
        // A switch during a write cannot reuse its reply in the new view.
        if (token !== revision) request('state');
      }
    }
    if (selected && !list(state.contacts).some(c => c.id === selected)) {
      selected = profile = null;
    }
    if (selected) {
      if (!profile) draw();
      status.textContent = (statusOwner === selected && state.status) || 'Updating...';
      return request('profile', selected);
    }
    draw();
  }

  function navigate(next, id = null) {
    if (!active) return;
    initial = launching = false;
    ++revision;
    review = null;
    reviewing=false; garment=null;
    tab = next;
    selected = id;
    profile = null;
    section = 'chat';
    external = null;
    draw();
    if (id) request('profile', id);
    else if (!state) request('state');
  }
  function draw() {
    if (releaseFocus) releaseFocus();
    threadUi = null;
    dismissReader = null;
    if (textReview && (textReview.c !== profile || selected !== profile?.id || section !== 'chat')) textReview = null;
    arrivalRow = meetingRow = paintMeeting = null;
    clearInterval(ticker);
    const browsing = section === 'library' && !selected;
    const editing = managing() || confirmingHome();
    back.hidden = !selected && !browsing && !editing;
    $('#refresh').hidden = !!textReview || confirmingHome() || (editing && !!review);
    $('nav').hidden = !!selected || browsing || editing;
    tabs.forEach(b => b.setAttribute('aria-pressed', String(b.dataset.tab === tab)));
    main.className = browsing ? 'library' : selected ? 'thread' : tab === 'discover' ? 'deck' : '';
    main.replaceChildren();
    main.scrollTop = 0;
    const ongoing = running();
    activity.hidden = browsing || !ongoing;
    if (!activity.hidden) activity.textContent = activityLine(ongoing);
    if (!state) return;
    const brand = $('.brand');
    if (brand?.dataset) brand.dataset.testing = state.developer ? 'yes' : 'no';
    status.textContent = (statusOwner === selected && state.status) ||
      (selected ? 'Choose a topic or make plans.' : 'Choose an action.');
    if (selected) {
      if (status.textContent === 'Choose a topic or make plans.') status.textContent = '';
      if (profile) renderDetail(profile);
      else main.append(node('p', 'muted', 'Opening conversation...'));
    } else if (tab === 'discover') discover();
    else if (tab === 'contacts') contacts();
    else if (browsing) showLibrary();
    else if (confirmingHome()) confirmHome();
    else if (editing) editContacts();
    else settings();
  }
  function enableSwipe(card, id) {
    let drag = null;
    function clear() {
      drag = null;
      card.dataset.drag = '';
      card.style.transform = '';
      card.dataset.choice = '';
    }
    card.onpointerdown = e => {
      if (writing || drag || e.isPrimary === false || e.button !== 0) return;
      drag = { x: e.clientX, y: e.clientY, pointer: e.pointerId };
      card.dataset.drag = '1';
      if (card.setPointerCapture) {
        try { card.setPointerCapture(e.pointerId); } catch (_) { clear(); }
      }
    };
    function track(e, release) {
      if (!drag || e.pointerId !== drag.pointer) return;
      const dx = e.clientX - drag.x, dy = e.clientY - drag.y;
      const horizontal = Math.abs(dx) > Math.abs(dy) * 1.4;
      const ready = horizontal && Math.abs(dx) >= Math.max(45, card.clientWidth * 0.22);
      if (release) {
        clear();
        const front = state && list(state.deck)[0];
        if (ready && tab === 'discover' && front && front.id === id && main.contains(card)) {
          request('swipe', id, dx > 0);
        }
      } else {
        const tilt = horizontal ? Math.max(-1, Math.min(1, dx / 105)) : 0;
        card.style.transform = 'translateX(' + (tilt * 42) + 'px) rotate(' + (tilt * 6) + 'deg)';
        card.dataset.choice = ready ? (dx > 0 ? 'Like' : 'Pass') : '';
      }
    }
    card.onpointermove = e => track(e, false);
    card.onpointerup = e => track(e, true);
    card.onpointercancel = card.onlostpointercapture = e => {
      if (drag && drag.pointer === e.pointerId) clear();
    };
  }
  function discover() {
    const deck = list(state.deck), c = deck[0];
    if (!c) {
      main.append(node('h2', '', 'No new profiles'), node('p', 'muted',
        'Meet people around the city, then refresh to see who is here.'));
      return;
    }
    const card = node('article', 'discover');
    card.setAttribute('aria-label', c.name + '. Swipe left to pass or right to like.');
    const about = node('div', 'about');
    const tastes = node('div', 'tastes');
    tastes.append(node('span', '', title(c.favorite)), node('span', '',
      ({drive:'Driving', hangout:'Hanging out', race:'Racing'})[c.activity] || title(c.activity)));
    const align = node('div','name');
    align.append(node('h1', '', c.name));
    if (fit(c)) align.append(node('b','fit',fit(c)));
    about.append(align, node('p', 'taste', title(c.personality) + '  /  Likes ' + c.style + ' style'), tastes);
    card.append(initials(c, true), node('span', 'remaining', deck.length + (deck.length === 1 ? ' profile' : ' profiles')), about);
    enableSwipe(card, c.id);
    const row = node('div', 'choices');
    for (const like of [false, true]) {
      const label = like ? 'Like' : 'Pass';
      const act = action(label, 'swipe', [c.id, like], like ? 'like' : 'pass');
      act.setAttribute('aria-label', label + ' ' + c.name);
      act.title = label;
      row.append(act);
    }
    main.append(card, row);
    if (state.status === 'Meet someone nearby or browse profiles.' || !state.status) {
      status.textContent = 'Swipe left to pass or right to like';
    }
  }
  function contacts() {
    const items = list(state.contacts);
    main.append(node('h2', '', 'Conversations (' + items.length + ')'));
    if (!items.length) main.append(node('p', 'muted', 'Match with a profile or meet someone in person.'));
    for (const c of items) {
      const b = button('', () => navigate('contacts', c.id), 'card contact');
      const copy = node('span', 'copy');
      const preview = c.typing ? 'Typing...' : typeof c.lastMessage === 'string' && c.lastMessage;
      copy.append(node('b', '', c.name), node('small', 'preview',
        c.typing ? preview : planSummary(c) || preview || title(c.personality) + ' / Likes ' + c.favorite));
      if (tier(c)) copy.append(node('small','tierLine',tier(c)));
      const value = node('span', 'score', score(c.points) + (tier(c) ? '%' : ' pts'));
      if (c.nearby === true) value.append(node('span', 'near', 'Nearby'));
      selectionKeys.set(b,'contact/' + c.id);
      b.append(initials(c), copy, value);
      main.append(b);
    }
    // Keep the displayed conversation previews current without replaying an invite.
    const pending = items.filter(c => waiting(c) || (c.meeting && !c.meeting.expired));
    let cursor = 0;
    if (pending.length) ticker = setInterval(async () => {
      if (!active || document.hidden || writing || polling || tab !== 'contacts' || selected) return;
      const token = revision;
      const item = pending[cursor++ % pending.length];
      const lifetime = session;
      polling = true;
      try {
        const fresh = await phone.call('connection.profile', item.id);
        if (!active || token !== revision || writing || selected || tab !== 'contacts' || !fresh || fresh.id !== item.id || !fresh.name) return;
        if (updateRow(fresh)) repaint();
      } catch (_) {
        // Retain the last acknowledged preview if the phone bridge is busy.
      } finally { if (lifetime === session) polling = false; }
    }, 2000);
  }
  // A read-only snapshot. No external requests, playback, or scoring from this view.
  let shelf;
  const baseFilters = {category:'Class', actors:'Actors', pack:'Pack', status:'Status'};
  const filterGroups = {category:'classes', actors:'actor counts', pack:'packs', status:'statuses',
    roles:'roles', surface:'surfaces'};
  const shelfLabel = (key, v) => key === 'actors' && v ? v + (v === 1 ? ' actor' : ' actors') : v;
  function openLibrary() {
    if (!active || writing) return;
    ++revision;
    const source = window.connectionLibrary || {};
    const scenes = list(source.scenes).filter(s => s && typeof s.id === 'string' && s.id && s.status);
    const packs = list(source.packs).filter(p => p && p.name);
    const totals = new Map();
    for (const s of scenes) totals.set(s.status, (totals.get(s.status) || 0) + 1);
    const extended = ['Sequence','Single','Catalogued','Inspect'].some(k => totals.has(k));
    const filters = extended ? {...baseFilters, roles:'Roles', surface:'Surface'} : baseFilters;
    const view = totals.has('Sequence') ? {status:'Sequence'}
      : !extended && totals.has('Indexed') ? {status:'Indexed'} : {};
    shelf = {version: source.version, scenes, packs, totals, view, extended, filters, page:0, packPage:0};
    section = 'library';
    draw();
  }
  function libraryBack() {
    if (shelf.detail) shelf.detail = null;
    else if (shelf.packDetail) shelf.packDetail = null;
    else if (shelf.filter) shelf.filter = null;
    else {
      shelf = null;
      navigate('settings');
      return;
    }
    draw();
  }
  function showLibrary() {
    const b = shelf;
    const {view,filters,extended} = b;
    const total = k => b.totals.get(k) || 0;
    const size = window.innerHeight >= 565 ? 4 : 3;
    const pager = (key, length, take) => {
      const n = Math.max(1, Math.ceil(length / take));
      b[key] = Math.min(n - 1, Math.max(0, b[key] || 0));
      const bar = node('div', 'shelfPager');
      const move = delta => {
        b[key] = Math.min(n-1, Math.max(0, b[key] + delta));
        repaint();
      };
      const jump = n >= 200 ? 100 : n >= 20 ? 10 : 0;
      const pageButton = (label, delta) => {
        const edge = delta < 0 ? 0 : n-1;
        const el = button(label, () => move(delta), '', b[key] === edge);
        if (jump) { el.style.width = '18%'; el.style.padding = '4px 1px'; }
        return el;
      };
      if (jump) bar.append(pageButton('−' + jump, -jump));
      bar.append(pageButton('Prev', -1),
        node('span','', (b[key]+1) + (jump ? '/' : ' / ') + n), pageButton('Next', 1));
      if (jump) bar.append(pageButton('+' + jump, jump));
      return bar;
    };
    // A fresh view object invalidates both caches on every filter change.
    // Page moves, detail reads and returning to the same list reuse the snapshot.
    if (b.cachedView !== view) {
      b.cachedView = view;
      b.matches = null;
      b.options = new Map();
    }
    const keys = Object.keys(view);
    const fits = (s, except) => keys.every(k => k === except || s[k] === view[k]);
    const item = (name, subtitle, fn) => {
      const row = button('', fn, 'shelfRow');
      row.append(node('strong','',name), node('small','',subtitle));
      return row;
    };
    const heading = node('div','shelfHeading');
    heading.append(node('h2','','Animation library'), node('small','',b.version ? 'v' + b.version : ''));
    main.append(heading);
    status.textContent = 'Reference only. No playback.';
    if (!b.scenes.length && !b.packs.length) {
      main.append(node('p','muted','No animation index is available. Your chats and plans still work.'));
      return;
    }
    if (b.packDetail) {
      const p = b.packDetail;
      main.append(node('h2','sceneTitle',p.name),
        node('p','shelfSummary',(Number(p.installed) || 0) + ' installed'),
        node('p','muted',p.access || 'Access unknown'));
      if (b.scenes.some(s => s.pack === p.name)) main.append(button('Browse pack',() => {
        b.view = {pack:p.name}; b.page=0; b.showPacks=false; b.packDetail=null; draw();
      },'primary'));
      main.append(button('Back to packs',libraryBack,'wide'));
      return;
    }
    if (b.detail) {
      const d = b.detail;
      main.append(node('h2','sceneTitle',d.name || d.id));
      const detail = node('div','sceneDetails');
      for (const [label, value] of [['Class',d.category], ['Actors',d.actors], ['Surface',d.surface],
        ['Roles',d.roles], ['Pack',d.pack], ['Status',d.status], ['Flow',d.flow],
        ['Notes',d.notes], ['Scene ID',d.id]]) {
        if (!value && (label === 'Roles' || label === 'Flow' || label === 'Notes')) continue;
        detail.append(node('small','',label),node('p','',String(value || 'Unknown')));
      }
      main.append(detail,button('Back to results',libraryBack,'wide'));
      return;
    }
    if (b.filter) {
      const k = b.filter;
      if (!b.options.has(k)) {
        const counts = new Map();
        for (const s of b.scenes) if (fits(s,k) && s[k]) counts.set(s[k],(counts.get(s[k]) || 0) + 1);
        const values = Array.from(counts.keys()).sort((a,c) => k === 'actors' ? a-c : String(a).localeCompare(String(c)));
        b.options.set(k,{counts,values});
      }
      const {counts,values} = b.options.get(k);
      const select = v => {
        b.view = {...view};
        if (v == null) delete b.view[k]; else b.view[k] = v;
        b.filter = null; b.page = 0; draw();
      };
      const take = size+1;
      const nav = pager('filterPage', values.length, take);
      main.append(node('p','shelfSummary','Filter by ' + filters[k].toLowerCase()),
        button('All ' + filterGroups[k],() => select(null)));
      for (const v of values.slice(b.filterPage*take,(b.filterPage+1)*take)) {
        const choice = button(shelfLabel(k,v) + ' (' + counts.get(v) + ')',() => select(v),'shelfOption');
        choice.setAttribute('aria-pressed', String(view[k] === v));
        main.append(choice);
      }
      if (values.length > take) main.append(nav);
      return;
    }
    const sections = node('div','pair');
    for (const [isPacks, text] of [[false,'Scenes'],[true,'Packs (' + b.packs.length + ')']]) {
      const t = button(text, () => { b.showPacks = isPacks; draw(); });
      t.setAttribute('aria-pressed', String(isPacks === !!b.showPacks));
      sections.append(t);
    }
    main.append(sections);
    if (b.showPacks) {
      const present = b.packs.filter(p => Number(p.installed) > 0).length;
      main.append(node('p','shelfSummary',present + ' installed   /   ' + (b.packs.length - present) + ' other listings'));
      const take = size+1;
      const nav = pager('packPage',b.packs.length,take);
      for (const p of b.packs.slice(b.packPage*take,(b.packPage+1)*take)) {
        const row = item(p.name,(Number(p.installed) || 0) + ' installed  /  ' + (p.access || 'Unverified'), () => {
          b.packDetail = p;
          draw();
        });
        main.append(row);
      }
      if (b.packs.length > take) main.append(nav);
      return;
    }
    const f = node('div',extended ? 'trio shelfFilters' : 'pair shelfFilters');
    for (const k of Object.keys(filters)) {
      const value = shelfLabel(k,view[k]);
      const action = button(value || filters[k], () => { b.filter = k; b.filterPage = 0; draw(); });
      action.setAttribute('aria-label',filters[k] + ' ' + (value || 'All'));
      action.title = value || filters[k];
      action.dataset.filter = k;
      f.append(action);
    }
    main.append(f);
    if (!b.matches) b.matches = keys.length ? b.scenes.filter(s => fits(s)) : b.scenes;
    const results = b.matches;
    const nav = pager('page',results.length,size);
    const summary = node('div','shelfSummary');
    summary.append(node('span','',results.length + ' results  /  ' +
      (extended ? b.scenes.length + ' total' : total('Indexed') + ' indexed')),
      button('Reset',() => {
        b.view = !extended && total('Indexed') ? {status:'Indexed'} : {};
        b.page = 0; draw();
      },'subtle'));
    main.append(summary);
    status.textContent = extended
      ? total('Sequence') + ' sequenced · ' + total('Single') + ' single · ' + total('Inspect') + ' to inspect'
      : total('Transition') + ' transitions  /  ' + total('Incomplete') + ' incomplete  /  ' + total('Skipped') + ' skipped';
    if (!results.length) main.append(node('p','muted','No matches. Reset or change a filter.'));
    for (const s of results.slice(b.page*size,(b.page+1)*size)) {
      const sub = [extended && s.status,s.actors && s.actors + 'P',s.category,s.surface,s.pack].filter(Boolean).join('  /  ');
      main.append(item(s.name || s.id,sub,()=>{ b.detail=s; draw(); }));
    }
    if (results.length > size) main.append(nav);
  }

  let review = null, contactPage = 0;
  const managing = () => !selected && tab === 'settings' && section === 'manage';
  const versioned = () => typeof state?.contactVersion === 'string' && state.contactVersion.length > 0;
  function manageContacts() {
    if (!active || writing || selected || tab !== 'settings') return;
    ++revision;
    review = null;
    contactPage = 0;
    section = 'manage';
    draw();
  }
  function leaveReview() {
    if (writing) return;
    if (!review) return navigate('settings');
    ++revision;
    review = null;
    draw();
  }
  function editContacts() {
    const roster = list(state.contacts);
    const count = roster.length;
    const stop = !versioned() || !!running() || writing;
    const size = 5;
    contactPage = Math.max(0,Math.min(contactPage,Math.ceil(count/size)-1));
    function choose(which, origin) {
      if (!active || writing || !managing() || review || stop || !main.contains(origin)) return;
      if (which && (!which.id || !roster.includes(which))) return;
      ++revision;
      review = {version:state.contactVersion, which, count};
      draw();
    }
    if (review) {
      const draft = review;
      const person = draft.which;
      const all = !person;
      const unit = count === 1 ? 'contact' : 'contacts';
      const panel = node('article','review');
      panel.setAttribute('role','alertdialog');
      panel.setAttribute('aria-label','Review deletion');
      if (person) panel.append(initials(person));
      panel.append(node('h2','',all ? 'Delete all ' + count + ' ' + unit + '?' : 'Delete ' + person.name + '?'),
        node('p','',all ? 'This removes every contact, chat, pending reply and plan from Plenty of Flakes.'
          : 'This removes this contact, chat, pending replies and plans from Plenty of Flakes.'),
        node('p','', 'NPC memories and native phone history stay intact. This cannot be undone.'));
      const keep = button(all ? 'Keep everyone' : 'Keep contact',leaveReview,'primary wide',writing);
      keep.setAttribute('autofocus','');
      const erase = button(all ? 'Confirm delete all' : 'Confirm delete',() => {
        if (!active || writing || !managing() || review !== draft || !main.contains(erase) ||
            stop || running() || !versioned() || draft.version !== state.contactVersion ||
            draft.count !== list(state.contacts).length || (person && !list(state.contacts).includes(person))) return;
        review = null;
        keep.disabled = true;
        erase.disabled = true;
        if (person) request('deleteContact',person.id,draft.version);
        else request('deleteAll',draft.version);
      },'danger wide',stop);
      panel.append(keep,erase);
      main.append(panel);
      status.textContent = 'Choose Keep to go back.';
      return;
    }
    main.append(node('h2','','Manage contacts'));
    const why = !count ? 'You have no contacts to remove.' : running() ? 'End the current activity before deleting contacts.'
      : !versioned() ? 'Refresh to load the latest contacts.' : 'Select a contact to review before deleting.';
    main.append(node('p','muted',why));
    const at = contactPage*size;
    for (const p of roster.slice(at,at+size)) {
      const row = button('',() => choose(p,row),'contact managePerson',stop || !p.id);
      const copy = node('span','copy');
      const context = planSummary(p) || cleanText(p.lastMessage) || title(cleanText(p.personality));
      copy.append(node('b','',p.name),node('small','preview',context));
      row.append(initials(p),copy,node('span','score',score(p.points)+' pts'));
      row.setAttribute('aria-label','Review '+p.name);
      if (roster[at] === p && !stop) row.setAttribute('autofocus','');
      main.append(row);
    }
    if (count>size) {
      const pager = node('div','shelfPager');
      pager.append(button('Previous',()=>{contactPage--;repaint();},'',!at),
        node('span','',(contactPage+1)+' / '+Math.ceil(count/size)),
        button('Next',()=>{contactPage++;repaint();},'',at+size>=count));
      main.append(pager);
    }
    if (count) {
      const bulk = button('Delete all contacts',() => choose(null,bulk),'danger wide',stop);
      main.append(bulk);
    }
    main.append(button('Back to settings',leaveReview,'wide'));
  }

  const confirmingHome = () => !selected && tab === 'settings' &&
    (section === 'home-set' || section === 'home-clear');
  function homeCard() {
    const panel = node('article','card entrance');
    const saved = state.homeSaved === true;
    panel.append(node('h2','','Jason\'s safehouse'),
      node('p','muted',saved ? 'Entrance saved. To replace it, stand outside the new entrance first.'
        : 'Stand outside Jason\'s safehouse at the entrance you want to use for meetups.'));
    function reviewHome(label,mode) {
      const b = button(label,() => {
        if (!active || writing || selected || tab !== 'settings' || !main.contains(b) ||
            state.homeSupported !== true || (mode === 'clear' && state.homeSaved !== true)) return;
        ++revision;
        section = 'home-' + mode;
        draw();
      },mode === 'set' ? 'primary wide' : 'wide',writing);
      panel.append(b);
    }
    reviewHome('Remember this entrance','set');
    if (saved) reviewHome('Forget entrance','clear');
    main.append(panel);
  }
  function confirmHome() {
    const forget = section === 'home-clear';
    const mode = forget ? 'clear' : 'set';
    const valid = () => confirmingHome() && section === 'home-' + mode &&
      state.homeSupported === true && (!forget || state.homeSaved === true);
    if (!valid()) { navigate('settings'); return; }
    const panel = node('article','review entrance');
    panel.setAttribute('role','alertdialog');
    panel.setAttribute('aria-label','Safehouse entrance');
    const question = forget ? 'Forget this entrance?' :
      state.homeSaved === true ? 'Replace the saved entrance?' : 'Remember this entrance?';
    const note = forget ? 'Remove Jason\'s saved safehouse entrance from Connection.'
      : 'Save your current position only if you are on foot outside the entrance to Jason\'s safehouse.';
    panel.append(node('h2','',question),node('p','',note));
    const keep = button('Go back',() => {
      if (active && !writing && valid() && main.contains(keep)) navigate('settings');
    },'primary wide');
    keep.setAttribute('autofocus','');
    const confirm = button(forget ? 'Confirm forget' : 'Confirm entrance',() => {
      if (!active || writing || !valid() || !main.contains(confirm)) return;
      keep.disabled = confirm.disabled = true;
      section = 'chat';
      request('home',mode);
    },forget ? 'danger wide' : 'wide');
    panel.append(keep,confirm);
    main.append(panel);
    status.textContent = 'Go back to leave the entrance unchanged.';
  }

  const styleNames = ['casual','sporty','smart','street'];
  let reviewing = false, garment = null;
  function developerCard() {
    const enabled = state.developer === true;
    const box = node('article','card testing');
    const turn = action(enabled ? 'Turn off developer mode' : 'Turn on developer mode',
      'developer',[!enabled, state.contactVersion],'wide', !versioned() || !!running());
    turn.setAttribute('role','switch');
    turn.setAttribute('aria-checked',String(enabled));
    box.append(node('h2','','Developer mode'),node('p','muted', running()
      ? 'Finish your outing before switching modes.'
      : enabled ? 'Temporary contacts start at 100%. Open Plans for hangouts and dates. Meet in person for animations.'
      : 'Try outings and animations with temporary contacts. Your real relationships stay saved.'),turn);
    if (enabled) {
      const any = list(state.contacts).length > 0;
      box.append(button(any ? 'Test contacts' : 'Find a test contact',
        () => navigate(any ? 'contacts' : 'discover'),'wide primary',writing));
    }
    main.append(box);
  }
  function wardrobeCard(view) {
    const card = node('article','card wardrobe');
    card.append(node('h2','','Current outfit'));
    const items = list(view?.items).filter(x => x && /^[A-F0-9]{8}$/.test(x.hash));
    const mix = view?.mix;
    const valid = typeof view?.revision === 'string';
    if (mix) {
      const band = node('div','styleBand'), legend = node('div','styleLegend');
      band.setAttribute('aria-hidden','true');
      for (const key of styleNames) {
        const pct = score(mix[key]);
        const strip = node('i',key);
        strip.style.width = pct + '%';
        band.append(strip);
        const entry = node('div');
        entry.append(node('i',key),node('span','',title(key)),node('b','',pct + '%'));
        legend.append(entry);
      }
      card.append(band,legend,node('small','',view.known + ' of ' + items.length + ' pieces classified'));
    } else if (view?.source === 'scanning') {
      card.append(node('p','muted','Checking what you’re wearing…'));
    } else {
      card.append(node('p','muted',items.length ? 'Choose a style for each unclassified piece below.'
        : 'No recognized items yet. Use a fallback style until clothing is detected.'));
      if (valid) {
        const fallback = node('div','pair');
        for (const key of styleNames) {
          const b = action(title(key),'style',[key,view.revision]);
          b.setAttribute('aria-pressed',String(key===view.fallback));
          fallback.append(b);
        }
        card.append(fallback);
        if (view.fallback) card.append(action('Clear fallback','style',['auto',view.revision],'wide'));
      }
    }
    if (valid && items.length) {
      const toggle = button(reviewing ? 'Hide items' : 'Review items',() => {
        reviewing=!reviewing; garment=null; repaint();
      },'wide',writing);
      toggle.setAttribute('aria-expanded',String(reviewing));
      card.append(toggle);
      if (reviewing) {
        for (const item of items) {
          const open = garment === item.hash;
          const b = button('',() => { garment=open ? null : item.hash; repaint(); },'piece',writing);
          selectionKeys.set(b,'piece/'+item.hash);
          b.setAttribute('aria-expanded',String(open));
          b.append(node('span','',title(item.label)),node('small','',item.tag ? title(item.tag) : '#' + item.hash));
          card.append(b);
          if (open) {
            const tags = node('div','pair');
            for (const k of styleNames) {
              const choice = action(title(k),'garment',[item.hash,view.revision,k]);
              choice.setAttribute('aria-pressed',String(item.tag===k));
              tags.append(choice);
            }
            card.append(node('small','','#' + item.hash + ' · Apply whenever worn'),tags);
            if (item.tag) card.append(action('Reset to automatic','garment',[item.hash,view.revision,'auto'],'wide'));
          }
        }
      }
    }
    return card;
  }

  function settings() {
    if (state.saveWarning) {
      const warning = node('article','card account');
      warning.setAttribute('role','alert');
      warning.append(node('h2','','Relationship storage'), node('p','muted', state.saveWarning));
      main.append(warning);
    }
    developerCard();
    let current = wardrobeCard(state.outfit);
    main.append(current);
    const token = revision;
    let pending = false;
    // Update only the clothing card. Leave the controller on the same control.
    ticker = setInterval(async () => {
      if (pending || writing || !active || revision!==token || reviewing || !main.contains(current)) return;
      pending = true;
      try {
        const view = await phone.call('connection.outfit');
        if (token!==revision || !active || writing || reviewing || !main.contains(current) ||
          !view?.revision || view.revision===state.outfit?.revision) return;
        state.outfit=view;
        if (current.replaceWith) {
          const next = wardrobeCard(view);
          current.replaceWith(next);
          current=next;
        }
      } catch (_) { /* Keep the last complete outfit until refresh. */ }
      finally { pending=false; }
    },1600);
    const info = node('article', 'card');
    info.append(node('h2', '', 'Animation backend'), node('p', 'muted', state.backend || 'Status unknown'),
      action('Check OStimGTA', 'backend', []));
    const privacy = node('article','card account');
    privacy.append(node('h2','','Contacts'),
      node('p','muted','Remove a contact or clear all conversations and plans.'),
      button('Manage contacts',manageContacts,'wide',writing));
    if (!state.developer) {
      if (state.homeSupported === true) homeCard();
      main.append(privacy);
    }
    main.append(button('Animation library', openLibrary, 'libraryLink wide', writing),info);
  }
  const signed = value => value > 0 ? '+' + value : String(value);
  const dayOf = minute => Number.isFinite(minute) && minute >= 0 ? Math.floor(minute / 1440) : null;
  function momentTime(minute, now) {
    const day = dayOf(minute);
    if (day == null) return '';
    const today = dayOf(now);
    const age = today == null ? -1 : today - day;
    const when = age < 0 ? '' : age === 0 ? 'Today' : age === 1 ? 'Yesterday' : age + ' days ago';
    const time = [Math.floor(minute / 60) % 24, Math.floor(minute) % 60].map(n => String(n).padStart(2, '0')).join(':');
    return [when, time].filter(Boolean).join(' · ');
  }
  function moments(c) {
    return list(c.history).filter(e => e && typeof e.label === 'string' && e.label.trim()).slice(0, 20);
  }
  // The server marks a completed milestone. A positive grade alone is not a bonus.
  // The small badge stays while this is the latest event. Only animate it once.
  const celebrated = new Set();
  function showBonus(c, entry) {
    const key = JSON.stringify([c.id, c.name, entry.label, entry.minute]);
    const fresh = !celebrated.has(key);
    if (fresh) {
      if (celebrated.size >= 128) celebrated.delete(celebrated.values().next().value);
      celebrated.add(key);
    }
    const card = node('div', fresh ? 'bonus celebration' : 'bonus');
    if (fresh) card.setAttribute('role', 'status');
    const message = node('div', 'copy');
    message.append(node('b', '', 'Conversation bonus'), node('span', '', entry.label));
    card.append(message);
    if (Number.isFinite(entry.grade)) card.append(node('strong', '', signed(entry.grade)));
    main.append(card);
  }
  // Phone Kit tracks an element independently of document.activeElement. Detach a
  // control when it becomes disabled so the SDK returns focus to the selected tab.
  function pageControls(container, moveOlder, moveNewer, historyView = false) {
    let older, newer;
    return function update(atStart, atEnd) {
      if (older && older.disabled === atStart && newer.disabled === atEnd) return;
      const key = historyView ? '' : 'subtle';
      const prev = older, next = newer;
      older = button('Older', () => { if (main.contains(container) && !older.disabled) moveOlder(); }, key, atStart);
      newer = button('Newer', () => { if (main.contains(container) && !newer.disabled) moveNewer(); }, key, atEnd);
      if (!historyView) {
        older.setAttribute('aria-label', atStart ? 'Oldest message' : 'Older messages');
        newer.setAttribute('aria-label', atEnd ? 'Latest message' : 'Newer messages');
      }
      if (prev && prev.disabled === atStart && next.disabled !== atEnd && next.replaceWith) {
        older = prev; next.replaceWith(newer);
      } else if (next && next.disabled === atEnd && prev.disabled !== atStart && prev.replaceWith) {
        newer = next; prev.replaceWith(older);
      } else if (historyView) container.replaceChildren(newer, older);
      else container.replaceChildren(older, newer);
    };
  }
  // Scene names are local to this installation. Persisted IDs are never shown
  // as titles or substituted into an outgoing message.
  let sceneSource, sceneNames;
  function sceneLabel(step, tastes) {
    const items = window.connectionLibrary?.scenes;
    if (!sceneNames || sceneSource !== items) {
      sceneSource = items;
      sceneNames = new Map();
      for (const item of list(items)) if (item?.id && item.name) sceneNames.set(item.id,item.name);
    }
    return sceneNames.get(step.scene) || tastes.find(t=>t.actions===step.action)?.label || 'Shared moment';
  }
  function paintMemories(panel,c) {
    const tastes = list(c.tastes), events = list(c.shared);
    panel.hidden = !tastes.length && !events.length;
    if (panel.hidden) return;
    panel.replaceChildren();
    const head = node('div','name');
    head.append(node('h2','','What they enjoy'), node('small','count','Attraction modifier ' + signed(c.perception || 0)));
    panel.append(head);
    for (const like of [true,false]) {
      const labels = tastes.filter(t=>t.like===like).map(t=>t.label).filter(Boolean);
      if (!labels.length) continue;
      const entry = node('p',like ? 'found' : 'locked');
      entry.append(node('b','',like ? 'Likes  ' : 'Avoid  '),node('span','',labels.join(' · ')));
      panel.append(entry);
    }
    if (events.length) panel.append(node('h2','','Recent moments'));
    for (const event of events) {
      const surface = {bed:'Bed',bench:'Bench',chair:'Chair',none:'Ground'}[event.surface];
      const meta = [event.date?'Date':'Time together',momentTime(event.minute,c.gameMinute),surface].filter(Boolean);
      const row = node('article','benefit');
      row.append(node('b','',event.place),node('p','muted',meta.join(' · ')),
        node('p','',list(event.steps).map(step=>sceneLabel(step,tastes)).join(' → ')),
        node('small','',[title(event.mood),'Bond ' + signed(event.delta),'Appeal ' + signed(event.appeal)].join(' · ')));
      panel.append(row);
    }
  }
  function followupList(c) {
    const rows = list(c.followups);
    if (!rows.length) return;
    const pending = rows.filter(f=>!f.discussed).length;
    const toggle = button(pending ? 'Follow-ups ('+pending+')' : 'Past follow-ups',()=>{
      if (!live()) return;
      panel.hidden = !panel.hidden;
      toggle.setAttribute('aria-expanded',String(!panel.hidden));
    }, 'wide libraryLink');
    const live = () => active && profile===c && selected===c.id && section==='history' && main.contains(toggle);
    const panel = node('div','dialogue');
    panel.hidden = true;
    toggle.setAttribute('aria-expanded','false');
    const blocked = () => writing || c.clockReady===false || c.dialogue?.active ||
      waiting(c) || c.pendingCount>0 || c.readyAt>Date.now();
    for (const f of rows) {
      const label = cleanText(f.title), body = cleanText(f.detail), ticket = cleanText(f.topic);
      if (!label || !body) continue;
      if (!ticket || f.discussed) {
        const row = node('div','companion');
        row.append(node('b','',label),node('small','',body));
        if (!f.discussed) row.append(node('p','muted','Finish your conversation or plans first.'));
        panel.append(row);
        continue;
      }
      const row = button(label,()=>{
        if (!live() || panel.hidden || !main.contains(row) || textReview || dismissReader) return;
        if (blocked()) { status.textContent='Wait for the current reply or message timer.'; return; }
        section='chat';
        textReview={c,ticket,text:body,label,blocked,sent:false};
        draw();
      },'opener wide');
      row.append(node('span','openerLine',body));
      row.setAttribute('aria-label','Review message. '+body);
      selectionKeys.set(row,JSON.stringify(['follow',c.id,ticket]));
      panel.append(row);
    }
    main.append(toggle,panel);
  }
  let historyOffset = 0;
  function timeline(c, entries) {
    const size = window.matchMedia?.('(max-height:520px)')?.matches ? 3 : 4;
    const heading = node('div', 'name historyTitle');
    const page = node('small');
    heading.append(node('b', '', 'Shared history'), page);
    main.append(heading);
    const rows = node('ol', 'timeline');
    rows.setAttribute('aria-label', 'Recent moments with ' + c.name);
    const pager = node('div', 'pair historyPager');
    const pageState = pageControls(pager, () => { historyOffset += size; fill(); },
      () => { historyOffset -= size; fill(); }, true);
    pager.hidden = entries.length <= size;
    function fill() {
      const end = Math.max(0, Math.ceil(entries.length / size) - 1) * size;
      historyOffset = Math.max(0, Math.min(end, historyOffset));
      pageState(historyOffset >= end, historyOffset === 0);
      const slice = entries.slice(historyOffset, historyOffset + size);
      rows.replaceChildren();
      page.textContent = slice.length ? (historyOffset + 1) + '–' + (historyOffset + slice.length) + ' of ' + entries.length : '';
      for (const entry of slice) {
        const row = node('li', entry.bonus === true ? 'moment milestone' : 'moment');
        const text = node('div', 'copy');
        text.append(node('b', '', entry.label));
        const detail = [entry.archived ? 'Earlier' : momentTime(entry.minute, c.gameMinute), entry.bonus === true ? 'Conversation bonus' : ''].filter(Boolean);
        if (detail.length) text.append(node('small', '', detail.join(' · ')));
        row.append(text);
        if (Number.isFinite(entry.grade)) {
          const tone = entry.grade < 0 ? 'loss' : entry.grade > 0 ? 'gain' : '';
          row.append(node('strong', 'grade ' + tone, signed(entry.grade)));
        }
        rows.append(row);
      }
    }
    fill();
    if (entries.length) main.append(rows, pager);
    else main.append(node('p','muted hint','Your shared moments will appear here as you spend time together.'));
    watchDetail(c, heading, () => 0);
  }
  // Only the coordinator knows whether this actor reached this meeting.
  // Never infer arrival just because the player is near the waypoint.
  let arrivalRow = null, meetingRow = null, paintMeeting = null;
  function arrivalText(c) {
    return typeof c.arrivalHint === 'string' ? c.arrivalHint.trim() : '';
  }
  function updateArrival(c) {
    if (!arrivalRow || !main.contains(arrivalRow)) return;
    const text = section === 'plans' && c.canJoin === true && !pinVeto(c) && c.meeting?.open ? '' : arrivalText(c);
    arrivalRow.hidden = !text;
    arrivalRow.className = c.canJoin === true && !pinVeto(c) && c.meeting?.open ? 'arrival ready' : 'arrival';
    if (arrivalRow.textContent !== text) arrivalRow.textContent = text;
    if (text && status.textContent === text) status.textContent = '';
  }
  function threadTabs(c) {
    const tabs = node('div', 'pair switch');
    for (const [key, label] of [['chat','Messages'], ['plans','Plans'], ['history','History'], ['profile','Profile']]) {
      const b = button(label, () => {
        if (!main.contains(tabs) || selected !== c.id || profile !== c) return;
        historyOffset = 0;
        section = key;
        draw();
      });
      b.setAttribute('aria-pressed', String(key === section));
      if (key === section) b.setAttribute('autofocus', '');
      tabs.append(b);
    }
    return tabs;
  }

  // Use the exact same portrait source and preview labels as the discovery deck.
  function contactProfile(c, tabs) {
    main.className = 'thread dossier';
    const hero = node('div','personPhoto');
    const info = node('div','photoLabel');
    const meter = node('div','photoMeta');
    const name = node('h1'), temperament = node('span'), points = node('span');
    meter.append(temperament,points);
    info.append(name,meter);
    const bio = node('article','aboutPerson'), traits = node('article','traits');
    const memories = node('article','traits');
    for (const panel of [bio,traits,memories]) {
      panel.dataset.focus = '';
      panel.setAttribute('tabindex','0');
    }
    const benefit = node('article','benefit');
    const heading = node('h2'), label = node('strong'), detail = node('p'), hint = node('small');
    const askArgs = testOuting(c,running()) ? [c.id,running().token] : [c.id];
    const ask = button('',() => {
      if (section === 'profile' && profile === c && main.contains(ask)) request('special',...askArgs);
    },'primary wide',true);
    benefit.append(heading,label,detail,ask,hint);
    const reply = button('Back to messages',() => {
      if (main.contains(reply) && profile === c) { section='chat'; draw(); }
    },'wide');
    main.append(tabs,hero,bio,traits,memories,benefit,reply);

    // Keep controller targets, scroll position and the photo intact through polls.
    let portraitKey, bioKey, traitKey;
    function paint() {
      const src = [c.name,c.photo,c.photoExact,c.appearance];
      if (!portraitKey || src.some((v,i) => v !== portraitKey[i])) {
        portraitKey=src;
        hero.replaceChildren(initials(c,true),info);
      }
      name.textContent = c.name;
      temperament.textContent = title(cleanText(c.personality));
      points.textContent = standing(c);
      const about = JSON.stringify([c.bio,c.interests,c.favorite,c.opening,c.rewardPercent,c.affinity,c.style]);
      if (about !== bioKey) {
        bioKey = about;
        bio.replaceChildren(node('h2','','About me'),node('p','',cleanText(c.bio) || 'Still getting to know each other.'));
        if (Number.isInteger(c.opening) && c.opening >= 0 && c.opening <= 3) {
          bio.append(node('p','found','First impression · ' + c.opening + '%'));
        }
        if (Number.isInteger(c.rewardPercent)) {
          bio.append(node('p','found','Attraction · ' + (c.rewardPercent/100).toFixed(2) + '× relationship gains'),
            node('small','', 'Likes ' + c.style + ' · ' + fit(c)));
        }
        const likes = [...new Set(list(c.interests).map(cleanText).filter(Boolean))];
        if (!likes.length && cleanText(c.favorite)) likes.push(c.favorite);
        if (likes.length) {
          const tags = node('div','interests');
          for (const like of likes) tags.append(node('span','',title(like)));
          bio.append(node('h2','','Interests'),tags);
        }
      }
      const facts = JSON.stringify([c.discoveries,c.discoveryCount,c.tastes,c.perception,c.shared]);
      if (facts !== traitKey) {
        traitKey=facts;
        paintMemories(memories,c);
        const discoveries = list(c.discoveries).map(cleanText).filter(Boolean);
        const total = Math.max(discoveries.length,Number.isSafeInteger(c.discoveryCount) && c.discoveryCount>0 ? c.discoveryCount : 2);
        const row = node('div','name');
        row.append(node('h2','','What you know'),node('span','count',discoveries.length+' / '+total));
        traits.replaceChildren(row);
        for (const fact of discoveries) traits.append(node('p','found',fact));
        if (discoveries.length < total) traits.append(node('p','locked','Complete two hangouts together. Each one reveals a trait.'));
      }
      const unlock = cleanText(c.unlock);
      const canAsk = !!unlock && !privateReason(c);
      benefit.className = unlock ? 'benefit earned' : 'benefit';
      heading.textContent = unlock ? 'Animation unlocked' : 'Animation locked';
      detail.className = unlock ? '' : 'locked';
      detail.textContent = unlock ? 'Requires an accepted invitation, a completed date and a compatible OStim pair.'
        : 'Reach 100 points and discover their private preference to unlock this animation.';
      label.hidden = ask.hidden = !unlock;
      ask.disabled = writing || !canAsk;
      ask.dataset.action = unlock ? 'special' : '';
      label.textContent=unlock;
      ask.textContent = unlock ? 'Ask for ' + unlock : '';
      hint.textContent = !unlock || canAsk ? '' : testOuting(c,running()) ? privateReason(c) : running() || c.danceActive
        ? 'Finish your current activity first.' : !c.nearby ? 'Meet in person to ask.' : privateReason(c);
      hint.hidden = !hint.textContent;
    }
    paint();
    watchDetail(c,hero,()=>0,null,paint);
  }

  // The SDK sends a ticket, never a copy of the preview. Replacing the profile,
  // closing the phone or leaving the view cancels the ticket.
  let textReview = null, resumeText = null, dismissReader = null;
  const longText = text => typeof text === 'string' &&
    (Array.from(text).length > 90 || /[\n\r]/.test(text));
  const legacyPage = new WeakMap();
  function previewLong(c, option, ticket, text, label, blocked) {
    if (!longText(text)) return;
    const summary = option.getAttribute('aria-label') || text;
    option.classList.add('longOption');
    option.replaceChildren();
    option.textContent = label || '';
    const excerpt = node('span','excerpt',text);
    excerpt.setAttribute('dir','auto');
    option.append(node('small','previewHint','Preview'),excerpt);
    option.setAttribute('aria-label','Preview message. ' + summary);
    option.onclick = () => {
      if (!active || writing || textReview || dismissReader || option.disabled ||
          selected !== c.id || profile !== c || section !== 'chat' ||
          !main.contains(option) || blocked()) return;
      const log = [...main.children].find(el => el.classList.contains('messages'));
      textReview = {c,ticket,text,label:label || option.dataset.intent,
        top:log?.scrollTop,blocked,sent:false};
      draw();
    };
    if (resumeText?.ticket === ticket) option.setAttribute('autofocus','');
  }
  function cancelPreview() {
    if (!textReview) return;
    if (textReview.sent) return navigate('contacts');
    resumeText = textReview;
    textReview = null;
    draw();
    resumeText = null;
  }
  function showPreview(draft) {
    const {c,ticket,text,label,blocked} = draft;
    main.className = 'thread messageReview';
    const topic = c.dialogue?.active;
    const title = node('h1','','To ' + c.name);
    const detail = node('p','previewMeta',[topic?.label,
      topic && 'Turn ' + topic.turn + ' of ' + topic.total,label].filter(Boolean).join(' / ') || 'Your message');
    const area = node('div','reviewArea');
    const body = node('p','bubble mine',text);
    body.setAttribute('dir','auto');
    area.append(body);
    const scroll = node('div','pair reviewScroll');
    const buttons = node('div','pair reviewActions');
    const live = () => active && profile === c && selected === c.id && section === 'chat' &&
      textReview === draft && main.contains(area);
    const cancel = button('Go back',() => { if (live()) cancelPreview(); });
    cancel.setAttribute('autofocus','');
    const send = button('Send message',() => {
      if (!live() || draft.sent || writing || blocked()) return;
      draft.sent = true;
      request('text',c.id,ticket);
    },'primary');
    send.dataset.action = 'text';
    send.setAttribute('aria-label','Send message to ' + c.name);
    function step(n) {
      if (!live()) return;
      area.scrollTop = Math.max(0,Math.min(area.scrollHeight-area.clientHeight,
        area.scrollTop + n * Math.max(1,area.clientHeight - 28)));
      sync();
    }
    const up = button('Read up',() => step(-1),'subtle');
    const down = button('Read down',() => step(1),'subtle');
    function sync() {
      if (!live()) return;
      // Keep both targets attached at either end so a held D-pad never
      // transfers focus to the send button at a scroll boundary.
      up.setAttribute('aria-disabled',String(area.scrollTop <= 1));
      down.setAttribute('aria-disabled',String(area.scrollTop >= area.scrollHeight - area.clientHeight - 1));
    }
    scroll.append(up,down);
    buttons.append(cancel,send);
    main.append(title,detail,area,scroll,buttons);
    status.textContent = 'Review your message before sending.';
    scroll.hidden = true;
    scroll.hidden = area.scrollHeight <= area.clientHeight;
    area.addEventListener?.('scroll',sync,{passive:true});
    sync();
    watchDetail(c,area,() => {
      send.disabled = draft.sent || writing || blocked();
      return Math.max(0,Math.ceil((c.readyAt - Date.now())/1000));
    });
  }
  function renderDetail(c) {
    if (textReview) return showPreview(textReview);
    const switcher = threadTabs(c);
    if (resumeText) for (const el of switcher.children) el.removeAttribute('autofocus');
    if (section === 'profile') return contactProfile(c,switcher);
    if (section === 'plans') main.className = 'thread planning';
    else if (section === 'history') main.className = 'thread memories';
    const entries = moments(c);
    const onDate = running()?.id === c.id && dateOf(running());
    const datePage = onDate && section === 'plans';
    const identity = node('div', 'identity');
    const copy = node('div', 'copy');
    copy.append(node('h1', '', c.name), node('small', '', title(c.personality) + ' / Likes ' + c.favorite));
    identity.append(initials(c), copy, node('span', c.nearby ? 'near' : 'away', c.nearby ? 'Nearby' : 'Away'));
    const meta = node('div', 'name');
    meta.append(node('small', '', 'Likes ' + c.style + ' style' + (fit(c) ? ' / ' + fit(c) : '')),
      node('b', 'score', standing(c)));
    main.append(identity, meta, points(c));
    if (section === 'chat' && entries[0]?.bonus === true) showBonus(c, entries[0]);
    else if (!datePage && section !== 'history' && (Number.isFinite(c.memoryScore) || c.lastInteraction)) {
      const recent = c.lastInteraction && [c.lastInteraction, Number.isFinite(c.lastGrade) ? signed(c.lastGrade) : ''].filter(Boolean).join(' ');
      const memory = Number.isFinite(c.memoryScore) ? 'Memory ' + signed(c.memoryScore) : '';
      main.append(node('p','prompt',[memory,recent].filter(Boolean).join(' / ')));
    }
    const plan = planSummary(c);
    if (!datePage && !(section === 'plans' && c.plan && c.meeting) && !hasCompanionStatus(running()) && (plan || c.dateAccepted)) {
      const pending = [c.dateAccepted && !onDate && !c.meeting?.date ? 'Date accepted' : '', plan];
      main.append(node('p', 'pending', pending.filter(Boolean).join(' / ')));
    }
    if (section !== 'history' && c.plan && c.meeting && !c.meeting.expired && !running()) {
      arrivalRow = node('p', 'arrival');
      arrivalRow.setAttribute('role', 'status');
      arrivalRow.setAttribute('aria-atomic', 'true');
      if (section !== 'plans') {
        main.append(arrivalRow);
        updateArrival(c);
      }
    }
    if (section === 'history') {
      main.append(switcher);
      followupList(c);
      timeline(c, entries);
      return;
    }
    if (section === 'plans') {
      main.append(switcher);
      return plans(c);
    }
    const log = node('div', 'messages');
    if (section === 'chat') threadUi = {log,syncPages};
    log.setAttribute('role', 'log');
    log.setAttribute('aria-label', 'Messages with ' + c.name);
    const history = list(c.messages);
    if (!history.length) log.append(node('p', 'muted', 'Pick a topic to start talking.'));
    for (const m of history) {
      const mine = m.who === 'you';
      const bubble = node('p', mine ? 'bubble mine' : 'bubble', m.text);
      bubble.setAttribute('aria-label', (mine ? 'You, ' : c.name + ', ') + m.text);
      bubble.setAttribute('dir','auto');
      log.append(bubble);
    }
    if (c.typing) {
      const tip = node('p', 'bubble', c.name + ' is typing...');
      tip.setAttribute('role','status');
      log.append(tip);
    } else if (waiting(c)) log.append(node('small', 'sent', 'Sent  /  Awaiting reply'));
    const pages = node('div', 'pair pager');
    const pageState = pageControls(pages, () => scroll(-1), () => scroll(1));
    const limit = () => Math.max(0, log.scrollHeight - log.clientHeight);
    function syncPages() {
      if (main.contains(log)) pageState(log.scrollTop <= 1, log.scrollTop >= limit() - 1);
    }
    function scroll(direction) {
      if (!main.contains(log)) return;
      log.scrollIntoView?.({block:'nearest'});
      const step = Math.max(1, log.clientHeight - 35);
      const next = Math.max(0, Math.min(limit(), log.scrollTop + step * direction));
      if (Math.abs(next - log.scrollTop) > 0.5) log.scrollTop = next;
      syncPages();
    }
    pageState(false, true);
    log.addEventListener?.('scroll', syncPages, {passive:true});
    if (section === 'chat' && history.some(m => longText(m.text))) {
      // Give the thread the whole viewport without re-rendering choices,
      // losing the active dialogue page or replacing the D-pad target.
      const bar = node('div','readerBar');
      const selectedTab = [...switcher.children].find(el => el.getAttribute('aria-pressed') === 'true');
      const toggle = button('Read thread',() => {
        if (!active || writing || profile !== c || !main.contains(bar)) return;
        const expanding = !dismissReader;
        const atEnd = log.scrollTop >= limit() - 1;
        const offset = log.scrollTop;
        dismissReader = expanding ? toggle.onclick : null;
        toggle.textContent = expanding ? 'Replies' : 'Read thread';
        toggle.setAttribute('aria-expanded',String(expanding));
        main.classList.toggle('reading',expanding);
        if (expanding) {
          selectedTab?.removeAttribute('autofocus');
          toggle.setAttribute('autofocus','');
        } else {
          toggle.removeAttribute('autofocus');
          selectedTab?.setAttribute('autofocus','');
        }
        pages.hidden = true;
        pages.hidden = log.scrollHeight <= log.clientHeight;
        log.scrollTop = atEnd ? limit() : Math.min(limit(),offset);
        syncPages();
        main.scrollTop = 0;
      },'subtle');
      toggle.setAttribute('aria-expanded','false');
      threadUi.expand = toggle.onclick;
      bar.append(pages,toggle);
      main.append(log,bar,switcher);
    } else main.append(log,pages,switcher);
    if (section === 'chat' && c.dialogue && typeof c.dialogue === 'object') {
      main.className = 'thread talking';
      dialogueChat(c, pin => {
        if (pin == null) return log.scrollTop >= limit() - 1;
        pages.hidden = true;
        pages.hidden = log.scrollHeight <= log.clientHeight;
        if (pin) log.scrollTop = limit();
        syncPages();
      });
    } else chat(c);
    // Preserve touch scrolling and expose history controls to the PhoneKit D-pad.
    pages.hidden = true;
    pages.hidden = log.scrollHeight <= log.clientHeight;
    log.scrollTop = resumeText?.top ?? limit();
    syncPages();
    const last = history[history.length - 1];
    if (last && last.text === status.textContent) status.textContent = 'Message delivered.';
  }
  const waiting = x => !!(x.pendingReply || x.typing || x.planPending || x.branchPending || x.dialogue?.waiting);
  function updateRow(fresh) {
    const contacts = list(state.contacts);
    const index = contacts.findIndex(x => x.id === fresh.id);
    if (index < 0) return false;
    const sessionChange = (fresh.activity === false || (fresh.activity && typeof fresh.activity === 'object' && fresh.activity.id))
      && JSON.stringify(state.activity) !== JSON.stringify(fresh.activity);
    if (sessionChange) state = {...state, activity:fresh.activity};
    const row = { ...contacts[index] };
    const last = list(fresh.messages).slice(-1)[0];
    if (last) row.lastMessage = last.text;
    for (const key of ['name', 'points', 'tierName', 'plan', 'meeting', 'nearby', 'dateAccepted', 'typing', 'planPending', 'pendingReply']) row[key] = fresh[key];
    if (tier(fresh)) row.tierName = tier(fresh);
    if (fresh.dialogue?.waiting) row.pendingReply = true;
    if (JSON.stringify(row) === JSON.stringify(contacts[index])) return !!sessionChange;
    state = { ...state, contacts: contacts.map((item,i) => i === index ? row : item) };
    return true;
  }
  function watchDetail(c, anchor, countdown, paintDate, paintProfile, paintCompanion) {
    let nextUpdate = Date.now() + 1000;
    function live() { return selected === c.id && profile === c && main.contains(anchor); }
    function signature(x, skipHint = false) {
      // A date's progress caption can change while navigating the same choices.
      // Keep every action ID and availability flag in the structural comparison.
      let session = dateOf(x.activity)
        ? {...x.activity, progress:null, date:{...x.activity.date, status:null}} : x.activity;
      // Only captions and progress can change in place. Ownership, permission,
      // waiting, interaction tickets and control availability still trigger redraw.
      // A hint can change while navigating the date choices. Preserve focus,
      // but rebuild the controls whenever the state, permission or token changes.
      if (paintCompanion && session?.handState) { session = {...session}; delete session.handHint; }
      if (hasCompanionStatus(session)) {
        session = {...session,companion:true,progress:null,phase:canRegroup(session,c.id),leisure:null};
      }
      return JSON.stringify([x.dialogue,x.tierName,x.opening,x.bio,x.interests,x.discoveries,x.discoveryCount,x.unlock,x.photo,x.photoExact,x.personality,x.name, x.messages, x.suggestions, x.branches, x.branchPending, x.pendingReply,
        x.memoryScore, x.lastInteraction, x.lastGrade, x.history, dayOf(x.gameMinute), x.meeting,
        skipHint ? null : [x.arrivalHint,x.arrivalStage,x.waitingAtVenue,x.atMeetingPin,x.contactDistance],
        x.canRepin, x.canJoin, !!(x.meeting && canMeet(x)), !!(x.meeting && pinVeto(x) && (x.canJoin ?? x.nearby)), x.canWithdraw, skipHint ? null : x.meetingDistance, x.typing, x.planPending, x.pendingCount,
        x.clockReady, x.privateBlock, x.testInviteToken, x.testInviteHint, x.outingInvites, x.followups, x.shared, x.perception, x.tastes, x.points, x.plan, session, x.dateAccepted, x.nearby, x.canAsk, x.canInvite, x.canHangout, x.canSelfie, x.danceActive]);
    }
    async function refresh() {
      if (!active || polling || writing || !live() || document.hidden || Date.now() < nextUpdate) return;
      const token = revision;
      const before = countdown();
      const lifetime = session;
      polling = true;
      nextUpdate = Date.now() + (waiting(c) ? 450 : paintCompanion || dateOf(c.activity) ||
        (c.meeting?.open && !c.meeting.expired) ? 1000 : 4000);
      try {
        const fresh = await phone.call('connection.profile', c.id);
        if (!active || token !== revision || !live() || writing || !fresh || fresh.id !== c.id || !fresh.name) return;
        const seconds = Math.max(0, Number(fresh.secondsUntilText) || 0);
        if (paintProfile) {
          const changedOuting = c.activity?.token !== fresh.activity?.token || c.outingInvites !== fresh.outingInvites;
          updateRow(fresh);
          if (waiting(c) && !waiting(fresh)) statusOwner = null;
          // Preserve the bound object and clear optional fields removed by a new snapshot.
          for (const k of Object.keys(c)) if (!(k in fresh)) delete c[k];
          Object.assign(c,fresh,{readyAt: Date.now() + seconds * 1000});
          const ongoing = running();
          activity.hidden = !ongoing;
          if (ongoing) activity.textContent = activityLine(ongoing);
          if (changedOuting) repaint();
          else paintProfile();
          return;
        }
        if (signature(fresh) === signature(c)) {
          const nextDate = dateOf(fresh.activity), priorDate = dateOf(c.activity);
          if ((nextDate && priorDate && nextDate.status !== priorDate.status) ||
              (paintCompanion && JSON.stringify(fresh.activity) !== JSON.stringify(c.activity))) {
            updateRow(fresh);
            c.activity = fresh.activity;
            if (paintDate) paintDate(nextDate);
            if (paintCompanion) {
              paintCompanion(c.activity);
              activity.textContent = activityLine(c.activity);
            }
          }
          if (Math.abs(seconds - before) > 1) c.readyAt = Date.now() + seconds * 1000;
          countdown();
          if (kitSelection?.disabled && main.contains(kitSelection) && !textReview) repaint();
          return;
        }
        // Keep the current message scroll, reply choices and D-pad focus
        // when just the coordinator's arrival note or its distance changes.
        const transientOnly = section === 'history' || section === 'profile' || (arrivalRow && main.contains(arrivalRow));
        if (transientOnly && signature(fresh, true) === signature(c, true)) {
          c.arrivalHint = fresh.arrivalHint;
          c.meetingDistance = fresh.meetingDistance;
          c.arrivalStage = fresh.arrivalStage;
          c.waitingAtVenue = fresh.waitingAtVenue;
          c.atMeetingPin = fresh.atMeetingPin;
          c.contactDistance = fresh.contactDistance;
          if (Math.abs(seconds - before) > 1) c.readyAt = Date.now() + seconds * 1000;
          updateArrival(c);
          if (paintMeeting && meetingRow && main.contains(meetingRow)) paintMeeting();
          countdown();
          return;
        }
        updateRow(fresh);
        const next = {...fresh, readyAt:Date.now() + seconds * 1000};
        const same = carryPage(c,next);
        if (waiting(c) && !waiting(fresh)) statusOwner = null;
        // Retain the preview only for this exact recipient, text and ticket.
        // The pending write and cooldown checks still run on confirmation.
        if (textReview?.c === c && !textReview.sent && same && c.name === next.name &&
            !waiting(next) && next.clockReady !== false && !seconds) {
          for (const k of Object.keys(c)) if (!(k in next)) delete c[k];
          Object.assign(c,next);
          if (!c.dialogue) legacyPage.set(c,legacyPage.get(next)||0);
          countdown();
          return;
        }
        profile = next;
        repaint();
      } catch (_) {
        // Keep the thread. Retrying a read cannot duplicate sends.
        nextUpdate = Date.now() + 5000;
      } finally { if (lifetime === session) polling = false; }
    }
    function pulse() {
      if (!live() || !active) return;
      const left = countdown();
      if (paintProfile || textReview || waiting(c) || c.clockReady === false || c.plan || running() || section === 'plans' || section === 'history') refresh();
      else if (!left) clearInterval(ticker);
    }
    ticker = setInterval(pulse, waiting(c) ? 500 : 1000);
    pulse();
  }
  function tier(c) {
    return cleanText(c.dialogue?.tier) || cleanText(c.tierName);
  }
  function standing(c) {
    const pct = Number.isFinite(c.dialogue?.percent) ? c.dialogue.percent : c.points;
    return tier(c) ? tier(c) + ' ' + score(pct) + '%' : score(c.points) + ' pts';
  }
  const tones = new Set(['warm','blunt','unsure','curious','playful','personal']);
  const dialoguePage = new WeakMap();
  function dialogueChat(c, syncLog) {
    const d = c.dialogue;
    const topic = d.active;
    const valid = item => item && cleanText(item.id) && cleanText(item.label);
    const busy = () => waiting(c) || c.clockReady === false;
    const live = () => active && selected === c.id && section === 'chat' &&
      profile === c && c.dialogue === d && main.contains(group);
    const compact = window.matchMedia?.('(max-width:360px), (max-height:620px)')?.matches;
    const size = compact ? 2 : 3;
    // Never append generic suggestions or a topic switch to an unfinished exchange.
    const entries = list(topic ? d.choices : d.topics).filter(valid);
    const exit = topic && valid(d.exit) ? d.exit : null;
    const total = Math.max(1, Math.ceil(entries.length / size));
    let page = Math.min(total - 1, dialoguePage.get(d) || 0);
    let sent = false;
    const group = node('section','dialogue');
    const heading = node('div','exchange');
    const subject = node('strong');
    const stage = node('small');
    heading.append(subject, stage);
    const prompt = node('p','sendState');
    prompt.setAttribute('role','status');
    const cards = node('div','lines');
    const controls = node('div','topicPager');
    const count = node('span');
    const sends = [];
    let minHeight = 0;
    const left = () => Math.max(0, Math.ceil((c.readyAt - Date.now()) / 1000));
    function blocked() { return writing || sent || busy() || left() > 0; }
    function option(t, ending = false) {
      const b = button(t.label, () => {
        if (!live() || !main.contains(b) || blocked() || dismissReader) return;
        // Remain locked between the write acknowledgement and the next profile.
        sent = true;
        request('text', c.id, t.id);
      }, ending ? 'wrap' : topic ? 'answer' : 'opener');
      b.dataset.action = 'text';
      selectionKeys.set(b,JSON.stringify(['ticket',topic?.label,topic?.turn,t.id,t.label,t.hint]));
      if (ending) {
        b.setAttribute('aria-label', 'Wrap up. ' + t.label);
      } else if (!topic) {
        const hint = cleanText(t.hint);
        const level = cleanText(t.tier);
        if (hint) b.append(node('span','openerLine',hint));
        b.setAttribute('aria-label',[level, t.label, hint].filter(Boolean).join('. '));
        const preview = () => {
          if (!live() || !main.contains(b)) return;
          subject.textContent = t.label;
          stage.textContent = level || tier(c);
        };
        b.onfocus = preview;
        b.onpointerenter = e => {
          if (e.pointerType === 'mouse' && (e.movementX || e.movementY)) preview();
        };
      } else if (!ending && tones.has(t.tone)) {
        b.dataset.tone = t.tone;
        b.dataset.intent = title(t.tone);
        b.setAttribute('aria-label', b.dataset.intent + '. ' + t.label);
      }
      previewLong(c,b,t.id,topic ? t.label : t.hint,topic ? '' : t.label,blocked);
      sends.push(b);
      return b;
    }
    function countdown() {
      const seconds = left();
      const text = sent || writing ? 'Sending...' : waiting(c) ? 'Waiting for a reply'
        : c.clockReady === false ? 'Waiting for the game clock'
        : seconds ? 'Next text in ' + seconds + ' s' : !sends.length ? 'No messages available'
        : topic ? 'Reply' : 'Start a topic';
      if (prompt.textContent !== text) prompt.textContent = text;
      for (const b of sends) b.disabled = blocked();
      return seconds;
    }
    function fill() {
      sends.length = 0;
      cards.replaceChildren();
      const slice = entries.slice(page * size, (page + 1) * size);
      count.textContent = (page + 1) + ' / ' + total;
      subject.textContent = topic ? topic.label : 'Choose a topic';
      stage.textContent = topic ? 'Turn ' + topic.turn + ' of ' + topic.total : entries.length + ' topics';
      for (const t of slice) cards.append(option(t));
      if (exit) cards.append(option(exit,true));
      countdown();
    }
    function change(delta) {
      if (!live() || writing || sent || dismissReader) return;
      const atEnd = syncLog?.();
      // A shorter last page must not pull the selected pager out from
      // underneath a held button or a finger.
      minHeight = Math.max(minHeight,cards.offsetHeight || 0);
      if (minHeight) cards.style.minHeight = minHeight + 'px';
      page = (page + delta + total) % total;
      dialoguePage.set(d,page);
      fill();
      // Keep the D-pad target attached even if this page has fewer rows.
      syncLog?.(atEnd);
    }
    if (total > 1) {
      controls.append(button('Previous',() => change(-1),'subtle'),count,
        button('Next',() => change(1),'subtle'));
    }
    group.setAttribute('aria-label',topic ? 'Reply to ' + topic.label : 'Conversation topics');
    const finished = cleanText(d.finished);
    if (!topic && finished) group.append(node('p','complete',finished));
    group.append(heading,prompt);
    const cue = cleanText(topic?.cue);
    if (cue) group.append(node('p','cue',cue));
    if (total > 1) group.append(controls);
    group.append(cards);
    main.append(group);
    fill();
    watchDetail(c,group,countdown);
  }

  function chat(c) {
    const prompt = node('p', 'prompt');
    const choicesNow = list(c.branches).filter(t => t && typeof t.id === 'string' && t.id &&
      typeof t.label === 'string' && t.label.trim()).map(t => ({topic:t.id,text:t.label,tone:t.tone}));
    const intents = new Map([['positive','Warm'],['indecisive','Unsure'],['negative','Blunt']]);
    const contextual = choicesNow.length >= 3 && choicesNow.slice(0,3).every(t => intents.has(t.tone));
    const topics = ['music','food','sports','cars','travel','movies'];
    const useTopics = c.suggestions == null && !choicesNow.length;
    const normal = c.suggestions == null ? topics.map(t => ({topic:t,text:title(t)}))
      : list(c.suggestions).filter(t => t && typeof t.text === 'string' && typeof t.topic === 'string' && t.text.trim());
    const options = (useTopics || c.branchPending) ? [] : choicesNow.concat(normal);
    const choices = node('div', useTopics ? 'trio' : 'suggestions');
    const step = !contextual && window.matchMedia?.('(max-width:310px), (max-height:520px)')?.matches ? 2 : 3;
    let page = legacyPage.get(c) || 0;
    function buildOptions() {
      choices.replaceChildren();
      for (const t of options.slice(page, page + step)) {
        const intent = intents.get(t.tone);
        const option = action(t.text, 'text', [c.id,t.topic],intent ? 'reply' : '');
        if (intent) {
          option.dataset.tone = t.tone;
          option.dataset.intent = intent;
          option.setAttribute('aria-label',intent + '. ' + t.text);
        }
        const send = option.onclick;
        option.onclick = () => {
          if (!dismissReader && main.contains(option) && section === 'chat' && profile === c && selected === c.id) send();
        };
        previewLong(c,option,t.topic,t.text,'',() => !!c.branchPending ||
          c.clockReady === false || c.readyAt > Date.now());
        choices.append(option);
      }
    }
    if (useTopics) {
      for (const t of topics) {
        choices.append(action(title(t), 'text', [c.id,t]));
      }
    } else {
      buildOptions();
    }
    function countdown() {
      const left = Math.max(0, Math.ceil((c.readyAt - Date.now()) / 1000));
      prompt.textContent = c.branchPending ? 'Waiting for a reply' : c.clockReady === false ? 'Waiting for the game clock'
        : left ? 'Next text in ' + left + ' s'
        : choices.children.length ? 'Send a message' : 'Waiting for a reply';
      for (const b of choices.children) b.disabled = writing || !!c.branchPending || c.clockReady === false || left > 0;
      return left;
    }
    if (options.length > step) {
      const line = node('div', 'name');
      const initialLabel = contextual ? 'Change topic' : 'More';
      const more = button(page ? page + step < options.length ? 'More' : page === step ? 'Previous' : 'First' : initialLabel, () => {
        page = page + step < options.length ? page + step : 0;
        legacyPage.set(c,page);
        buildOptions();
        more.textContent = !page ? initialLabel : page + step < options.length ? 'More' : page === step ? 'Previous' : 'First';
        countdown();
      }, 'subtle');
      more.style.width = 'auto';
      line.append(prompt, more);
      main.append(line);
    } else main.append(prompt);
    main.append(choices);
    watchDetail(c, prompt, countdown);
  }
  // All scheduled actions are bound to the rendered contact and meeting.
  // A poll, tab change, or closed handset invalidates detached button handlers.
  function planAction(c,label,fn,args,cls='',disabled=false) {
    const b = action(label,fn,args,cls,disabled);
    const execute = b.onclick;
    const stamp = c.meeting?.at;
    selectionKeys.set(b,JSON.stringify(['plan',stamp,fn,label,args]));
    b.onclick = () => {
      if (active && !writing && main.contains(b) && selected === c.id && profile === c &&
          section === 'plans' && c.meeting?.at === stamp) execute();
    };
    return b;
  }
  function cancelAction(c) {
    if (!c.plan && c.canWithdraw) return planAction(c,'Withdraw invitation','cancelPlan',[c.id,'pending'],'wide');
    const at = c.meeting?.at;
    const args = Number.isFinite(at) ? [c.id,at] : [c.id];
    return planAction(c,'Cancel plan','cancelPlan',args,'wide');
  }
  function metres(d) {
    return Number.isFinite(d) && d >= 0
      ? (d >= 1000 ? (d / 1000).toFixed(1) + ' km' : Math.round(d) + ' m') : '';
  }
  function meetingSummary(c) {
    const m = c.meeting;
    const label = m.mode === 'pickup' ? 'Pickup' : 'Meet';
    const distance = m.hasPoint ? metres(c.meetingDistance) : '';
    const time = m.expired ? 'Expired' : m.hold ? 'Held until you arrive' : m.untilTime ? 'Until ' + m.untilTime : '';
    return [label + ' / ' + venue(m), distance, time].filter(Boolean).join(' / ');
  }
  function venue(m) {
    return cleanText(m.place) || (m.hasPoint ? 'Meeting pin' : 'Meet in person');
  }
  const categories = new Map([['bar','Bar'],['restaurant','Restaurant'],['store','Store'],['home','Safehouse']]);
  const stages = new Map([
    ['walking','On the way'], ['busy','Delayed'], ['blocked','Route blocked'],
    ['looking','Finding a route'], ['nearby','Finding a path'], ['visible','Waiting for a clear path'],
    ['relocating','Catching up'], ['unconfirmed','Checking location'], ['failed','Unavailable'],
    ['at_pin','Checking position'], ['summoning','Arranging arrival'], ['unavailable','Unavailable'],
    ['waiting','Locating contact'], ['arrived','Checking position']
  ]);
  const pinVeto = c => c.meeting?.hasPoint === true && c.atMeetingPin === false;
  const canMeet = c => !pinVeto(c) && (typeof c.canJoin === 'boolean' ? c.canJoin :
    c.nearby === true && !c.arrivalStage && typeof c.waitingAtVenue !== 'boolean');
  function arrivalPhase(c) {
    if (!c.meeting.open) return 'Scheduled';
    if (c.canJoin === true && !pinVeto(c)) return 'Ready to join';
    if (c.arrivalStage === 'busy') return 'Delayed';
    if (c.waitingAtVenue === true) return 'Waiting at venue';
    return stages.get(c.arrivalStage) || (c.nearby === true ? 'Nearby' : 'Checking location');
  }
  function meetingControls(c, busy) {
    const m = c.meeting;
    const expired = !!m.expired;
    const validTime = Number.isSafeInteger(m.at) && m.at >= 0;
    const pickup = m.mode === 'pickup';
    const ready = !busy && !c.planPending && c.canHangout && canMeet(c) && m.open === true &&
      !expired && c.clockReady !== false && validTime;
    const start = m.date ? 'Start date' : 'Start ' + c.plan;
    const card = node('article','meetCard');
    const header = node('div','meetHead');
    const kind = pickup ? 'Pickup' : m.date ? 'Date' : plansLabel(c.plan);
    const badge = node('b','',expired ? 'Expired' : !validTime ? 'Check time' :
      c.clockReady === false ? 'Clock unavailable' : !m.open ? 'Scheduled' : ready ? 'Ready' : 'Pending');
    header.append(node('span','',[kind,categories.get(m.category)].filter(Boolean).join(' / ')),badge);
    const name = node('h2','',venue(m));
    card.append(header,name);
    const windowLabel = [m.day,m.time].filter(Boolean).join(' ') || 'Time unavailable';
    card.append(node('p','meetTime',m.hold ? 'Held until you arrive or cancel' : windowLabel + (m.untilTime ? ' to ' + m.untilTime : '') + ' in game'));
    // Older bridges expose a single summary row. Keep that contract when no
    // separate coordinator fields exist, including its live distance updates.
    const modern = () => typeof c.atMeetingPin === 'boolean' || !!c.arrivalStage ||
      typeof c.waitingAtVenue === 'boolean' || Number.isFinite(c.contactDistance) || categories.has(m.category);
    meetingRow = node('p','prompt');
    const you = node('p','meetYou');
    const them = node('p','meetThem');
    const positions = node('div','positions');
    positions.append(you,them);
    card.append(meetingRow,positions);
    function set(el,text) { if (el.textContent !== text) el.textContent = text; }
    function updatePositions() {
      const split = modern();
      name.hidden = !split;
      meetingRow.hidden = split;
      set(meetingRow,split ? '' : meetingSummary(c));
      positions.hidden = expired || !split;
      if (positions.hidden) return;
      const away = metres(c.meetingDistance);
      const distance = metres(c.contactDistance);
      const pin = !m.hasPoint ? 'No pin' : c.atMeetingPin === true ? 'At the pin'
        : away ? away + ' from pin' : c.atMeetingPin === false ? 'Away from pin' : 'Pin distance unknown';
      const present = ready || (m.open && c.waitingAtVenue === true && c.arrivalStage !== 'busy');
      const phase = arrivalPhase(c);
      set(you,'You / ' + pin);
      set(them,[c.name,phase,distance && distance + ' from you'].filter(Boolean).join(' / '));
      them.className = present ? 'meetThem arrived' : 'meetThem';
    }
    if (arrivalRow && !expired) card.append(arrivalRow);
    const actions = node('div',m.hasPoint && !expired ? 'pair meetTools' : 'meetTools');
    if (!expired) {
      const kickoff = planAction(c,start,'startPlan',[c.id,c.plan,m.at],'primary',!ready);
      actions.append(kickoff);
      if (m.hasPoint) {
        const route = planAction(c,'Set waypoint','route',validTime ? [c.id,m.at] : [c.id],ready ? '' : 'primary');
        route.setAttribute('aria-label','Set waypoint for ' + venue(m));
        actions.append(route);
      }
      card.append(actions);
    }
    const next = node('p','meetGuide');
    card.append(next);
    main.append(card);
    updateArrival(c);
    paintMeeting = () => {
      updatePositions();
      const how = expired ? (c.canResume ? 'Resume the plan at this location or cancel it.' : 'This time has passed. Cancel the plan to arrange another.')
        : !validTime ? 'Refresh to check the scheduled time.'
        : c.clockReady === false ? 'Waiting for the game clock.'
        : busy ? 'Finish dancing first.'
        : c.planPending ? 'Wait for their reply.'
        : !c.canHangout ? 'Reach 15 points to start.'
        : ready && m.hold ? 'Close the phone to start automatically on foot.' : ready ? 'Choose ' + start + ' and close the phone.'
        : !m.open ? 'Close the phone while you wait for the meeting time.'
        : arrivalText(c) ? ''
        : c.arrivalStage === 'busy' ? 'Give them a moment. Your plan is saved.'
        : c.arrivalStage === 'blocked' ? 'Wait at the entrance and leave a clear path.'
        : ['failed','unavailable'].includes(c.arrivalStage) ? 'Refresh to check their location or cancel to reschedule.'
        : c.atMeetingPin === true && c.waitingAtVenue === true ? 'Walk up on the same level, in sight, then close the phone.'
        : c.atMeetingPin === true && c.arrivalStage === 'summoning' ? 'Wait near the entrance while their arrival is confirmed.'
        : !m.hasPoint ? 'Meet in person to start. There is no waypoint.'
        : c.atMeetingPin === true ? 'Wait for ' + c.name + ' to come within sight.'
        : !modern() ? 'Get close to the pin and your contact. They must be in the area to join.'
        : pickup ? 'Follow the waypoint to pick up ' + c.name + '.'
        : 'Meet your contact at the pin to start.';
      next.hidden = !how;
      set(next,how);
    };
    paintMeeting();
  }

  function endArgs(a) {
    return cleanText(a.token) ? [a.id,false,a.token] : [a.id];
  }
  function showDate(c, a, date) {
    // Actions are valid only on the live contact, from this particular render.
    // Event and scene IDs are opaque capabilities supplied by the coordinator.
    const busy = c.danceActive === true || a.checking === true;
    const hasKey = item => !!item && typeof item.id === 'string' && !!item.id.trim();
    const scenes = d => d.scenes == null ? [d.scene] : list(d.scenes);
    const bound = (label, fn, args, cls, disabled) => {
      const b = action(label,fn,args,cls,disabled);
      const send = b.onclick;
      b.onclick = () => {
        const current = running(), live = dateOf(current);
        if (!live || current.token !== a.token || (fn !== 'cancelPlan' && current.checking === true) || current.id !== c.id || selected !== c.id || profile !== c || section !== 'plans' || !main.contains(b)) return;
        if (fn === 'date' && (args[2] === 'scene' ? !scenes(live).some(x => x?.id === args[1]) : live.event?.id !== args[1])) return;
        send();
      };
      return b;
    };
    const choose = (item, verb, label, cls, allowed) =>
      bound(label, 'date', [c.id,item.id,verb], cls, busy || allowed === false);
    const card = node('section', 'dateCard');
    card.setAttribute('aria-label', 'Date with ' + c.name);
    const title = cleanText(date.title);
    const heading = node('div', 'dateHeading');
    heading.append(node('b','',title || dateState(date)));
    if (date.completed === true && title) heading.append(node('span','near','Complete'));
    card.append(heading);
    const line = node('p', 'dateStatus');
    line.setAttribute('role','status');
    function paintDate(d) {
      const caption = a.checking === true ? sessionHint(a) : cleanText(d.status) || (busy ? 'Dancing together' : 'Close the phone to continue your date.');
      if (line.textContent !== caption) line.textContent = caption;
      if (caption === status.textContent) status.textContent = '';
    }
    paintDate(date);
    card.append(line);
    const usedLabels = new Set(), sceneKeys = new Set();
    const event = date.event;
    if (a.checking !== true && hasKey(event)) {
      const offer = node('div', 'dateOffer');
      const label = cleanText(event.label), alternate = cleanText(event.altLabel);
      const heading = cleanText(event.title), detail = cleanText(event.detail) || cleanText(event.hint);
      if (heading) offer.append(node('strong','',heading));
      if (detail) offer.append(node('p','',detail));
      if (label) {
        usedLabels.add(label);
        offer.append(choose(event,'do',label,'primary',event.canDo));
      }
      const options = node('div', alternate && event.canSkip !== false ? 'pair' : 'dateChoices');
      if (alternate && !usedLabels.has(alternate)) {
        usedLabels.add(alternate);
        options.append(choose(event,'alt',alternate,'',event.canAlt));
      }
      if (event.canSkip !== false && !usedLabels.has('Skip')) {
        usedLabels.add('Skip');
        options.append(choose(event,'skip','Skip','subtle',true));
      }
      if (options.children.length) offer.append(options);
      if (offer.children.length) card.append(offer);
    }
    const choices = node('div','dateScene');
    for (const scene of a.checking === true ? [] : scenes(date)) {
      if (!hasKey(scene) || sceneKeys.has(scene.id)) continue;
      const label = cleanText(scene.label);
      if (!label || usedLabels.has(label)) continue;
      sceneKeys.add(scene.id);
      usedLabels.add(label);
      choices.append(choose(scene,'scene',label,'',scene.canDo));
      if (cleanText(scene.detail)) choices.append(node('p','',cleanText(scene.detail)));
      if (sceneKeys.size === 3) break;
    }
    if (choices.children.length) card.append(choices);
    main.append(card);
    const paint = companionPanel(c,a);
    const together = canRegroup(a,c.id);
    const controls = node('div', together ? 'pair dateTools' : 'dateTools');
    if (together) controls.append(bound(a.relaxed ? 'Stay together' : 'Let them mingle','regroup',[c.id],'',busy));
    controls.append(bound('End date','cancelPlan',endArgs(a),'',false));
    main.append(controls);
    const entries = list(date.history).map(x => cleanText(x) || cleanText(x?.label)).filter(Boolean);
    if (entries.length) {
      const log = node('section','dateHistory');
      const labels = node('div','name');
      const page = node('small');
      labels.append(node('b','','Date history'),page);
      const rows = node('ol');
      log.append(labels,rows);
      let offset = 0;
      const pager = node('div','pair');
      const previous = button('Previous', () => {offset -= 3; fill();},'subtle');
      const next = button('Next', () => {offset += 3; fill();},'subtle');
      function fill() {
        offset = Math.min(Math.floor((entries.length-1)/3)*3,Math.max(0,offset));
        rows.replaceChildren();
        const slice = entries.slice(offset,offset+3);
        for (const item of slice) rows.append(node('li','',item));
        previous.disabled = offset === 0;
        next.disabled = offset + 3 >= entries.length;
        if (entries.length > 3) page.textContent = (offset+1) + '–' + (offset+slice.length) + ' of ' + entries.length;
      }
      fill();
      if (entries.length > 3) { pager.append(previous,next);log.append(pager); }
      main.append(log);
    }
    watchDetail(c, line, testInvitations(c,a), paintDate, null, paint);
  }
  function plans(c) {
    const near = c.nearby === true;
    const active = c.danceActive === true;
    const id = c.id;
    const ongoing = running();
    if (ongoing && ongoing.id === id) {
      if (dateOf(ongoing)) return showDate(c, ongoing, ongoing.date);
      const label = ongoing.kind === 'drive' ? 'End drive' : 'End hangout';
      const hint = node('p','muted hint',sessionHint(ongoing));
      const paint = companionPanel(c,ongoing);
      const toggle = canRegroup(ongoing, id);
      if (toggle) {
        const box = node('div', 'companion');
        const relaxed = ongoing.relaxed;
        box.append(node('b', '', relaxed ? 'Free to mingle' : 'Staying together'),
          node('p', '', relaxed ? 'Call them back to walk with you.' : 'Let them explore the area while you hang out.'),
          action(relaxed ? 'Stay together' : 'Let them mingle', 'regroup', [id], 'primary', active));
        main.append(box);
      }
      const note = ongoing.awarded
        ? 'Reward earned. You can keep spending time together.'
        : 'Progress pauses while the phone is open. Earn one reward after 30 active seconds.';
      const end = action(label,'cancelPlan',endArgs(ongoing),'wide');
      const send = end.onclick;
      end.onclick = () => {
        const current = running();
        if (section === 'plans' && selected === id && profile === c && current?.id === id &&
            current.token === ongoing.token && !dateOf(current)) send();
      };
      main.append(hint,end);
      if (ongoing.checking !== true) main.append(node('p','muted',note));
      watchDetail(c,hint,testInvitations(c,ongoing),null,null,paint && (current => {
        paint(current);
        hint.textContent = sessionHint(current);
      }));
      return;
    }
    if (ongoing) {
      const hint = node('p','muted hint','Finish your activity with ' + (ongoing.name || 'your companion') + ' before starting another.');
      main.append(hint);
      if (c.plan || c.canWithdraw) main.append(cancelAction(c));
      watchDetail(c,hint,()=>0);
      return;
    }
    const row = node('div', 'pair');
    const invitations = [];
    const scheduled = c.plan && c.meeting;
    if (scheduled) {
      meetingControls(c,active);
      if (c.canResume && c.meeting.expired) main.append(planAction(c,'Resume meetup','repin',[id,c.plan,c.meeting.at],'primary wide',active || c.planPending));
    }
    else if (c.plan) main.append(node('p','savedPlan','Saved plan without a time or pin. Meet in person or cancel to reschedule.'));
    if (c.canRepin === true && c.plan && !c.meeting?.hasPoint) {
      main.append(planAction(c,'Get meeting spot','repin',[id,c.plan,c.meeting?.at || 0],'primary wide',active || c.planPending));
    }
    if (!scheduled) for (const kind of ['hangout','drive']) {
      const label = near && c.plan === kind ? 'Start ' + kind
        : (kind === 'drive' ? 'Plan a drive' : 'Plan hangout');
      const option = planAction(c,label, 'activity', [id, kind], '',
        active || !c.canHangout || (!!c.plan && (!near || c.plan !== kind)));
      if (!c.plan && c.canHangout && !active) invitations.push(option);
      row.append(option);
    }
    const available = c.canAsk === true && !c.dateAccepted && !c.plan && !c.meeting;
    const date = planAction(c,c.dateAccepted ? 'Date accepted' : 'Ask out', 'ask', [id], available ? 'primary' : '', !available || active);
    if (available) {
      const invite = node('div','dateInvite');
      const words = node('div','copy');
      words.append(node('b','','Plan a date'), node('small','','Invite ' + c.name + ' by text. Their reply sets the time and place.'));
      invite.append(words,date);
      main.append(invite,node('p','prompt casual','Casual plans'));
      if (!active) invitations.push(date);
    }
    row.append(action('Selfie', 'selfie', [id], '', active || !near || !c.canSelfie));
    const dance = action(active ? 'Dance active' : 'Dance with me', 'dance', [id], available ? '' : 'primary wide', !near || active);
    row.append(available ? dance : date);
    main.append(row);
    if (c.plan || c.canWithdraw) main.append(cancelAction(c));
    if (!available) main.append(dance);
    const privateButton = action('Private invitation', 'invite', [id], 'wide', !!privateReason(c));
    main.append(privateButton);
    const next = !c.canHangout ? 'Hangouts and drives unlock at 15 points.'
      : !c.canSelfie ? 'Selfies unlock at 30 points.'
      : !c.canAsk ? 'Dates unlock at 55 points.'
      : !c.canInvite ? 'Private invitations need a completed date and 70 points.'
      : '';
    const here = scheduled ? '' : c.plan ? (near ? 'Select Start ' + c.plan + ' and close the phone.'
        : 'Your plan is saved. Start it when you are together in person.')
      : c.canHangout ? 'Send an invitation by text. Check their reply for the time and place.' : '';
    const hint = node('p', 'muted hint');
    main.append(hint);
    watchDetail(c, hint, () => {
      const left = Math.max(0, Math.ceil((c.readyAt - Date.now()) / 1000));
      const notice = c.branchPending ? 'Waiting for a reply.' : c.planPending ? (c.typing ? c.name + ' is typing...' : 'Invitation sent. Waiting for a reply.')
        : c.clockReady === false ? 'Waiting for the game clock.'
        : left ? 'Send another invitation in ' + left + ' s.' : '';
      const reason = privateReason(c);
      privateButton.disabled = writing || !!reason;
      privateButton.title = reason;
      for (const b of invitations) b.disabled = writing || !!notice || !!c.dialogue?.active;
      hint.textContent = scheduled ? '' : c.plan && !c.planPending ? here : [notice || here, next].filter(Boolean).join(' ');
      if (near && c.canInvite && !active && reason) hint.textContent = reason;
      hint.hidden = !hint.textContent;
      return left;
    });
  }

  tabs.forEach(b => { b.onclick = () => navigate(b.dataset.tab); });
  function goBack() {
    if (textReview) return cancelPreview();
    if (dismissReader) return dismissReader();
    if (confirmingHome()) return navigate('settings');
    if (managing()) return leaveReview();
    if (section === 'library' && !selected) { libraryBack(); return; }
    if (section === 'plans' || section === 'history' || section === 'profile') {
      section = 'chat';
      draw();
    } else navigate('contacts');
  }
  back.onclick = goBack;
  window.addEventListener('phone-back', event => {
    if (active && (selected || managing() || confirmingHome() || section === 'library')) {
      event.preventDefault();
      goBack();
    }
  });
  $('#refresh').onclick = () => request('state');
  function endSession() {
    // The host drops its pending calls on close. A stale web reply or timeout
    // must never resume a closed thread or release a new session's write lock.
    ++revision;
    ++session;
    active = initial = launching = writing = polling = false;
    clearInterval(ticker);
    textReview = resumeText = dismissReader = threadUi = null;
    if (releaseFocus) releaseFocus();
    reviewing=false; garment=null;
    review = shelf = selected = statusOwner = external = state = profile = null;
    section = 'chat';
  }
  phone.on('close', endSession);
  phone.on('open', payload => {
    const id = payload && payload.openContact;
    // The initial state read starts on page load, sometimes before "open".
    if (initial && active && !state) {
      if (id) external = id;
      return;
    }
    if (initial && active && selected && (!id || selected === id)) return;
    endSession();
    active = launching = firstRead = true;
    external = id;
    draw();
    request('state');
  });
  request('state').finally(() => { initial = false; });
})();
