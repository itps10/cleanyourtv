(function () {
  'use strict';

  var favorites = [
    { name: 'Xbox', style: 'xbox', message: 'Xbox Cloud estava na Philco. Para usar um console na LG, abra Entradas.' },
    { name: 'Netflix', style: 'netflix', ids: 'netflix com.webos.app.netflix' },
    { name: 'prime video', style: 'prime', ids: 'amazon' },
    { name: 'Disney+', image: 'assets/disney.png', ids: 'com.disney.disneyplus-prod' },
    { name: 'HBO Max', style: 'hbo', ids: 'com.hbo.hbomax com.wbd.stream' },
    { name: 'YouTube', style: 'youtube', ids: 'youtube.leanback.v4 com.webos.app.youtube' },
    { name: 'YT Music', style: 'music', message: 'Abra o YouTube e selecione Música no menu do app.' }
  ];
  var extraApps = [
    { name: 'Globoplay', ids: 'com.globo.globotv' },
    { name: 'Navegador', ids: 'com.webos.app.browser' },
    { name: 'LG Content Store', ids: 'com.webos.app.discovery' }
  ];
  var hdmi = [
    { name: 'HDMI 1', ids: 'com.webos.app.hdmi1' },
    { name: 'HDMI 2', ids: 'com.webos.app.hdmi2' }
  ];
  var overlay = document.getElementById('overlay');
  var panel = document.getElementById('panel-content');
  var notice = document.getElementById('notice');
  var notifyTimer;
  var previousFocus;
  var ps4Port = localStorage.getItem('aurora.ps4') === '1' ? 1 : 0;

  function showNotice(message) {
    notice.textContent = message;
    notice.hidden = false;
    clearTimeout(notifyTimer);
    notifyTimer = setTimeout(function () { notice.hidden = true; }, 4700);
  }

  function launch(ids) {
    if (!window.webOS || !window.webOS.service || !window.PalmServiceBridge) {
      showNotice('Este atalho está disponível na TV LG.');
      return;
    }
    var options = ids.split(' ');
    function tryLaunch(index) {
      window.webOS.service.request('luna://com.webos.applicationManager', {
        method: 'launch',
        parameters: { id: options[index] },
        onFailure: function (error) {
          if (index + 1 < options.length) {
            tryLaunch(index + 1);
            return;
          }
          var code = error && error.errorCode;
          showNotice('Atalho indisponível nesta LG.' + (code ? ' Código ' + code + '.' : ''));
        }
      });
    }
    tryLaunch(0);
  }

  function buildTile(item) {
    var button = document.createElement('button');
    button.type = 'button';
    button.className = 'app ' + (item.style || '');
    button.setAttribute('aria-label', item.name);
    if (item.ids) { button.setAttribute('data-app', item.ids); }
    if (item.action) { button.setAttribute('data-action', item.action); }
    if (item.message) { button.setAttribute('data-note', item.message); }
    if (item.image) {
      var image = document.createElement('img');
      image.src = item.image;
      image.alt = item.name;
      button.appendChild(image);
    } else {
      if (item.style === 'youtube' || item.style === 'music') {
        var play = document.createElement('span');
        play.className = 'play';
        play.setAttribute('aria-hidden', 'true');
        button.appendChild(play);
      }
      var logo = document.createElement('span');
      logo.className = 'logo';
      logo.textContent = item.name;
      button.appendChild(logo);
    }
    return button;
  }

  function renderTiles(items, parent) {
    items.forEach(function (item) { parent.appendChild(buildTile(item)); });
  }

  function openPanel(title, items) {
    if (overlay.hidden) {
      previousFocus = document.activeElement;
      if (history.pushState) { history.pushState({ panel: true }, ''); }
    }
    document.getElementById('panel-title').textContent = title;
    panel.textContent = '';
    renderTiles(items, panel);
    overlay.hidden = false;
    panel.querySelector('button').focus();
  }

  function closePanel() {
    if (overlay.hidden) { return; }
    overlay.hidden = true;
    if (previousFocus) { previousFocus.focus(); }
  }

  function back() {
    if (history.state && history.state.panel) { history.back(); }
    else { closePanel(); }
  }

  function activate(button) {
    var action = button.getAttribute('data-action');
    var app = button.getAttribute('data-app');
    var message = button.getAttribute('data-note');
    if (app) { launch(app); return; }
    if (message) { showNotice(message); return; }
    switch (action) {
    case 'inputs':
      openPanel('Entradas', hdmi.concat([{ name: 'Configurar HDMI do PS4', action: 'ps4-config' }]));
      break;
    case 'library':
      openPanel('Todos os apps', favorites.concat(extraApps));
      break;
    case 'ps4':
      launch(hdmi[ps4Port].ids);
      break;
    case 'ps4-config':
      openPanel('HDMI do PS4', [{ name: 'Salvar HDMI 1', action: 'ps4-hdmi1' }, { name: 'Salvar HDMI 2', action: 'ps4-hdmi2' }]);
      break;
    case 'ps4-hdmi1':
    case 'ps4-hdmi2':
      ps4Port = action === 'ps4-hdmi2' ? 1 : 0;
      localStorage.setItem('aurora.ps4', String(ps4Port));
      back();
      showNotice('PS4 configurado para ' + hdmi[ps4Port].name + '.');
      break;
    case 'close':
      back();
      break;
    }
  }

  function center(element) {
    var rect = element.getBoundingClientRect();
    return { x: (rect.left + rect.right) / 2, y: (rect.top + rect.bottom) / 2 };
  }

  function moveFocus(key) {
    var horizontal = key === 37 || key === 39;
    var positive = key === 39 || key === 40;
    var buttons = (overlay.hidden ? document : overlay).querySelectorAll('button');
    var current = document.activeElement;
    var origin = center(current);
    var best = null;
    var bestScore = Infinity;
    Array.prototype.forEach.call(buttons, function (button) {
      if (button === current || !button.offsetWidth) { return; }
      var target = center(button);
      var dx = target.x - origin.x;
      var dy = target.y - origin.y;
      var advance = (horizontal ? dx : dy) * (positive ? 1 : -1);
      if (advance < 4) { return; }
      var lateral = Math.abs(horizontal ? dy : dx);
      var score = advance + lateral * 4;
      if (score < bestScore) {
        bestScore = score;
        best = button;
      }
    });
    if (best) { best.focus(); }
  }

  function tick() {
    var date = new Date();
    var days = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];
    var months = ['jan', 'fev', 'mar', 'abr', 'mai', 'jun', 'jul', 'ago', 'set', 'out', 'nov', 'dez'];
    function pad(value) { return value < 10 ? '0' + value : String(value); }
    document.getElementById('time').textContent = pad(date.getHours()) + ':' + pad(date.getMinutes());
    document.getElementById('day').textContent = days[date.getDay()] + ', ' + date.getDate() + ' ' + months[date.getMonth()];
    document.getElementById('network').textContent = navigator.onLine === false ? 'Sem rede' : 'Wi-Fi';
  }

  document.addEventListener('click', function (event) {
    var node = event.target;
    while (node && node !== document && node.tagName !== 'BUTTON') { node = node.parentNode; }
    if (node && node.tagName === 'BUTTON') { activate(node); }
  }, false);
  document.addEventListener('keydown', function (event) {
    var key = event.keyCode;
    if (key >= 37 && key <= 40) {
      event.preventDefault();
      moveFocus(key);
    } else if (key === 13 && document.activeElement.tagName === 'BUTTON') {
      event.preventDefault();
      activate(document.activeElement);
    } else if ((key === 27 || key === 461) && !overlay.hidden) {
      event.preventDefault();
      back();
    }
  }, false);
  window.addEventListener('popstate', closePanel, false);

  var dock = document.getElementById('favorites');
  renderTiles(favorites, dock);
  dock.querySelector('button').focus();
  tick();
  setInterval(tick, 10000);
}());
