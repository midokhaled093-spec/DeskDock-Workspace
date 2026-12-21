(() => {
  const $ = (selector, root = document) => root.querySelector(selector);
  const $$ = (selector, root = document) => [...root.querySelectorAll(selector)];
  document.addEventListener('click', event => {
    if (event.target.closest('[data-photo-open]')) $('.photo-dialog')?.showModal();
    if (event.target.closest('[data-photo-close]')) $('.photo-dialog')?.close();
    if (event.target.matches('.photo-dialog')) event.target.close();
    if (event.target.closest('[data-view-3d]')) {
      const dialog = $('.model-dialog');
      dialog.showModal();
      import('./model-viewer.js').then(module => module.openModel(dialog)).catch(() => {
        $('.model-stage', dialog).textContent = '3D preview is unavailable in this browser.';
      });
    }
    if (event.target.closest('[data-model-close]')) $('.model-dialog')?.close();
  });
  const money = value => Number(value).toLocaleString('en-EG', {
    minimumFractionDigits: 2, maximumFractionDigits: 2
  }) + ' EGP';
  let toastTimer;
  function toast(message) {
    const el = $('#toast');
    if (!el || !message) return;
    el.textContent = message;
    el.classList.add('visible');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => el.classList.remove('visible'), 3000);
  }
  function closeDrawer() {
    const overlay = $('#cart-overlay');
    if (overlay) overlay.hidden = true;
  }
  async function openDrawer() {
    const response = await fetch('/cart-preview');
    if (!response.ok) return;
    const data = await response.json();
    const list = $('#drawer-items');
    list.replaceChildren();
    data.items.forEach(item => {
      const row = document.createElement('div');
      row.className = 'drawer-row';
      const image = document.createElement('img');
      image.src = item.image_url;
      image.alt = '';
      const copy = document.createElement('div');
      const title = document.createElement('strong');
      title.textContent = item.name;
      const detail = document.createElement('small');
      detail.textContent = item.quantity + ' × ' + money(item.price);
      copy.append(title, document.createElement('br'), detail);
      row.append(image, copy);
      list.append(row);
    });
    $('#drawer-subtotal').textContent = money(data.subtotal);
    $('#cart-overlay').hidden = false;
    $('#close-drawer').focus();
  }
  function checkoutInit(start = 0) {
    const form = $('[data-checkout]');
    if (!form) return;
    document.documentElement.classList.add('js-ready');
    const steps = $$('[data-checkout-step]', form);
    let current = start;
    function render() {
      steps.forEach((step, index) => step.classList.toggle('current', index === current));
      $$('[data-step-label]', form).forEach((label, index) => {
        label.classList.toggle('active', index === current);
        label.classList.toggle('done', index < current);
      });
      form.dataset.currentStep = current;
      if (current === 2) {
        const values = new FormData(form);
        const delivery = {standard:'Standard delivery', express:'Express delivery', pickup:'Studio pickup'};
        const payment = {cash_on_delivery:'Cash on delivery', demo_card:'Demo card payment'};
        const lines = [
          ['Ship to', [values.get('address'), values.get('city'), values.get('postal')].filter(Boolean).join(', ')],
          ['Phone', values.get('phone')],
          ['Delivery', delivery[values.get('delivery')]],
          ['Payment', payment[values.get('payment')]]
        ];
        const details = $('[data-review-details]', form);
        details.replaceChildren();
        lines.forEach(([label, value]) => {
          const row = document.createElement('div');
          const heading = document.createElement('strong');
          heading.textContent = label + ': ';
          row.append(heading, document.createTextNode(value || ''));
          details.append(row);
        });
      }
    }
    function updateTotal() {
      const selected = $('input[name="delivery"]:checked', form);
      const total = $('#order-total');
      if (!selected || !total) return;
      const fee = Number(selected.dataset.fee);
      $('#shipping-fee').textContent = money(fee);
      total.textContent = money(Number(total.dataset.base) + fee);
      render();
    }
    $$('.next-step', form).forEach(button => button.addEventListener('click', () => {
      const invalid = $(':invalid', steps[current]);
      if (invalid) { invalid.reportValidity(); return; }
      current = Math.min(2, current + 1);
      render();
    }));
    $$('.prev-step', form).forEach(button => button.addEventListener('click', () => {
      current = Math.max(0, current - 1); render();
    }));
    $$('input[name="delivery"],input[name="payment"]', form).forEach(input => input.addEventListener('change', updateTotal));
    form.addEventListener('submit', event => {
      if (current < 2) {
        event.preventDefault();
        $('.next-step', steps[current])?.click();
      }
    });
    render();
    updateTotal();
  }
  async function refreshMain() {
    const oldCheckout = $('[data-checkout]');
    const values = oldCheckout ? new FormData(oldCheckout) : null;
    const step = oldCheckout ? Number(oldCheckout.dataset.currentStep || 0) : 0;
    const response = await fetch(location.href);
    if (!response.ok) throw new Error('Could not refresh the page.');
    const doc = new DOMParser().parseFromString(await response.text(), 'text/html');
    const replacement = $('#page-content', doc);
    if (!replacement) throw new Error('Could not refresh the page.');
    $('#page-content').replaceWith(replacement);
    const newCheckout = $('[data-checkout]');
    if (values && newCheckout) {
      for (const [name, value] of values.entries()) {
        if (name === 'csrf' || name === 'back') continue;
        const field = newCheckout.elements.namedItem(name);
        if (field) field.value = value;
      }
    }
    checkoutInit(step);
  }
  document.addEventListener('submit', async event => {
    const form = event.target.closest('form[data-live]');
    if (!form) return;
    event.preventDefault();
    const mode = form.dataset.live;
    const data = new FormData(form, event.submitter);
    const button = event.submitter;
    if (button) button.disabled = true;
    try {
      const response = await fetch(form.action, {
        method: 'POST', body: data, headers: {'X-DeskDock-Async': '1'}
      });
      if (!response.ok) throw new Error('Please try again.');
      const result = await response.json();
      $$('.cart-count').forEach(el => el.textContent = result.cart_count);
      const message = result.messages.map(pair => pair[1]).join(' ');
      toast(message);
      const failed = result.messages.some(pair => pair[0] === 'error');
      if (failed) return;
      if (mode === 'add') await openDrawer();
      if (mode === 'refresh') await refreshMain();
      if (mode === 'favorite') {
        const id = Number(data.get('id'));
        if (location.pathname.endsWith('/favorites')) {
          await refreshMain();
        } else {
          $$('form[data-live="favorite"]').forEach(f => {
            if (Number($('input[name="id"]', f)?.value) !== id) return;
            const b = $('button', f);
            const saved = result.saved_ids.includes(id);
            b.classList.toggle('is-saved', saved);
            b.setAttribute('aria-pressed', String(saved));
            b.setAttribute('aria-label', saved ? 'Remove from saved items' : 'Save item');
          });
        }
      }
    } catch (error) { toast(error.message || 'Please try again.'); }
    finally { if (button) button.disabled = false; }
  });
  document.addEventListener('click', event => {
    const step = event.target.closest('[data-step]');
    if (step) {
      const control = step.closest('.quantity-control');
      const input = $('input', control);
      const min = Number(input.min || 1), max = Number(input.max || 100000);
      input.value = Math.max(min, Math.min(max, Number(input.value) + Number(step.dataset.step)));
      if (step.closest('.cart-edit')) step.closest('form').requestSubmit();
    }
    const scroll = event.target.closest('[data-scroll]');
    if (scroll) $('.category-rail')?.scrollBy({left: Number(scroll.dataset.scroll) * 320, behavior: 'smooth'});
    if (event.target.id === 'close-drawer' || event.target.id === 'continue-shopping' ||
        event.target.id === 'cart-overlay') closeDrawer();
  });
  document.addEventListener('change', event => {
    if (event.target.matches('.cart-edit input[name="quantity"]')) event.target.form.requestSubmit();
  });
  document.addEventListener('keydown', event => { if (event.key === 'Escape') closeDrawer(); });
  checkoutInit();
})();
