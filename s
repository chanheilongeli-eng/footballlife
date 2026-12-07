// ==UserScript==
// @name         FootLife 訓練點數調整器
// @namespace    https://football.bearledger.app
// @version      1.2
// @description  自由調整訓練點數、可選堂數、能力成長等
// @author       You
// @match        https://football.bearledger.app/*
// @match        https://*.bearledger.app/*
// @grant        none
// @run-at       document-idle
// ==/UserScript==

(function () {
  'use strict';

  // ========== 可自行調整的預設值 ==========
  const CONFIG = {
    defaultPool: 50,          // 預設給的訓練/分配點數
    forceTrainSlots: 6,       // 強制可選訓練堂數（原本通常是 3~4）
    boostAbility: false,      // 是否自動小幅提升能力（建議關掉）
    boostAmount: 1,           // 每次提升的數值
    autoSave: true,           // 修改後是否自動存檔
  };

  // ========== 工具函式 ==========
  function toast(msg, duration = 2500) {
    const el = document.createElement('div');
    el.textContent = msg;
    el.style.cssText = `
      position: fixed; top: 20px; right: 20px; z-index: 999999;
      background: #1a1a2e; color: #eee; padding: 12px 18px;
      border-radius: 8px; font-size: 14px; box-shadow: 0 4px 12px rgba(0,0,0,.4);
      border: 1px solid #4a4a6a; max-width: 280px;
    `;
    document.body.appendChild(el);
    setTimeout(() => el.remove(), duration);
  }

  function safeSave() {
    try {
      if (typeof saveGame === 'function') {
        saveGame();
        return true;
      }
    } catch (e) {}
    return false;
  }

  function refreshBoard() {
    try {
      if (typeof board === 'function') board();
    } catch (e) {}
  }

  // ========== 核心功能 ==========
  function setPool(amount) {
    if (typeof S === 'undefined' || !S) {
      toast('目前沒有進行中的生涯，請先開始或載入存檔');
      return;
    }
    S.pool = Number(amount) || 0;
    toast(`訓練點數 (S.pool) 已設為 ${S.pool}`);
    if (CONFIG.autoSave) safeSave();
    refreshBoard();
  }

  function forceMoreTrainSlots() {
    if (typeof training !== 'function') {
      toast('找不到 training 函式');
      return;
    }

    // 只 patch 一次
    if (window.__fl_train_patched) {
      toast('訓練堂數已強制開放（重新整理後需再執行一次）');
      return;
    }

    const original = training;
    training = function (...args) {
      // 呼叫原始函式
      const result = original.apply(this, args);

      // 嘗試在 trainUI 被呼叫時強制可選數量
      // 因為 trainUI 的第二個參數是可選堂數
      const origTrainUI = trainUI;
      if (!window.__fl_trainUI_patched) {
        trainUI = function (courses, slots, callback) {
          // 強制使用設定的堂數
          const forcedSlots = CONFIG.forceTrainSlots;
          toast(`訓練堂數已強制設為 ${forcedSlots} 堂`);
          return origTrainUI.call(this, courses, forcedSlots, callback);
        };
        window.__fl_trainUI_patched = true;
      }

      return result;
    };

    window.__fl_train_patched = true;
    toast(`已啟用強制 ${CONFIG.forceTrainSlots} 堂訓練（下次進入訓練時生效）`);
  }

  function addAbility(amount = 1) {
    if (typeof S === 'undefined' || !S || !S.ab) {
      toast('目前沒有球員資料');
      return;
    }
    Object.keys(S.ab).forEach(k => {
      S.ab[k] = Math.min(99, (S.ab[k] || 0) + amount);
    });
    toast(`所有能力 +${amount}`);
    if (CONFIG.autoSave) safeSave();
    refreshBoard();
  }

  function showStatus() {
    if (typeof S === 'undefined' || !S) {
      toast('目前沒有進行中的生涯');
      return;
    }
    console.log('===== FootLife 狀態 =====');
    console.log('年齡:', S.age, '年份:', S.year);
    console.log('目前 pool (訓練點數):', S.pool);
    console.log('能力:', S.ab);
    console.log('潛力:', S.pot);
    toast(`年齡 ${S.age}｜點數 ${S.pool ?? 0}（詳情看 Console）`);
  }

  // ========== 建立控制面板 ==========
  function createPanel() {
    if (document.getElementById('fl-cheat-panel')) return;

    const panel = document.createElement('div');
    panel.id = 'fl-cheat-panel';
    panel.style.cssText = `
      position: fixed; bottom: 20px; right: 20px; z-index: 999998;
      background: #16162a; border: 1px solid #3a3a5a; border-radius: 12px;
      padding: 14px; width: 240px; font-family: system-ui, sans-serif;
      box-shadow: 0 8px 24px rgba(0,0,0,.5); color: #e0e0e0; font-size: 13px;
    `;

    panel.innerHTML = `
      <div style="font-weight:600; margin-bottom:10px; display:flex; justify-content:space-between; align-items:center;">
        <span>FootLife 調整器</span>
        <button id="fl-close" style="background:none;border:none;color:#aaa;cursor:pointer;font-size:16px;">×</button>
      </div>

      <div style="margin-bottom:8px;">
        <label>訓練點數 (pool)</label>
        <div style="display:flex; gap:6px; margin-top:4px;">
          <input id="fl-pool" type="number" value="${CONFIG.defaultPool}" min="0" max="9999"
            style="flex:1; padding:6px 8px; border-radius:6px; border:1px solid #444; background:#0f0f1a; color:#fff;">
          <button id="fl-set-pool" style="padding:6px 12px; border-radius:6px; border:none; background:#4a6cf7; color:#fff; cursor:pointer;">設定</button>
        </div>
      </div>

      <div style="display:flex; flex-direction:column; gap:6px; margin-top:10px;">
        <button id="fl-force-slots" style="padding:8px; border-radius:6px; border:none; background:#2a9d8f; color:#fff; cursor:pointer;">
          強制 ${CONFIG.forceTrainSlots} 堂訓練
        </button>
        <button id="fl-add-ability" style="padding:8px; border-radius:6px; border:none; background:#e76f51; color:#fff; cursor:pointer;">
          所有能力 +${CONFIG.boostAmount}
        </button>
        <button id="fl-status" style="padding:8px; border-radius:6px; border:none; background:#333; color:#ddd; cursor:pointer;">
          查看目前狀態
        </button>
      </div>

      <div style="margin-top:10px; font-size:11px; color:#888; line-height:1.4;">
        建議先用遊戲內建備份存檔功能備份。<br>
        修改後記得存檔再繼續玩。
      </div>
    `;

    document.body.appendChild(panel);

    // 事件綁定
    document.getElementById('fl-close').onclick = () => panel.remove();
    document.getElementById('fl-set-pool').onclick = () => {
      const val = document.getElementById('fl-pool').value;
      setPool(val);
    };
    document.getElementById('fl-force-slots').onclick = forceMoreTrainSlots;
    document.getElementById('fl-add-ability').onclick = () => addAbility(CONFIG.boostAmount);
    document.getElementById('fl-status').onclick = showStatus;
  }

  // ========== 快捷鍵 ==========
  document.addEventListener('keydown', (e) => {
    // Alt + T 開啟/關閉面板
    if (e.altKey && e.key.toLowerCase() === 't') {
      e.preventDefault();
      const existing = document.getElementById('fl-cheat-panel');
      if (existing) existing.remove();
      else createPanel();
    }
    // Alt + P 快速設定預設點數
    if (e.altKey && e.key.toLowerCase() === 'p') {
      e.preventDefault();
      setPool(CONFIG.defaultPool);
    }
  });

  // ========== 啟動 ==========
  // 等頁面穩定後再建立面板
  setTimeout(() => {
    createPanel();
    console.log('%c[FootLife 調整器] 已載入', 'color:#4a6cf7; font-weight:bold');
    console.log('快捷鍵：Alt + T 開關面板｜Alt + P 快速設定點數');
  }, 1500);

})();
