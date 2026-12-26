# Skill：Web 佈署檢查

來自 POCKET VANGUARD 的實戰教訓，佈署前逐項確認：

1. **pck 內容**：字串表（locale/strings.tsv）等資源必須真的匯出進 pck；編輯器 F5 讀得到檔案、測不出缺漏，要檢查 pck 實際內容。
2. **版本一致**：main、gh-pages、線上檔案三者雜湊一致才算佈署完成。
3. **embed 比例**：itch.io embed 尺寸用遊戲原生比例的整數倍，不要用直式尺寸裝橫向畫面（會拉長變形）。
4. **手機版面**：觸控按鍵夠大、面板填滿不留大片黑區、直式橫式都實機看過。
5. **在地化**：中英切換、瀏覽器語言預設、存檔語言記憶，Web 版專屬行為要另外驗。
6. **AI 揭露**：itch.io 勾選 Code／Graphics／Sounds／Text & Dialog；公開文案不寫程序合成音效（音效為 AI 生成）。
