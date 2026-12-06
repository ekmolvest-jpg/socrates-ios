import SwiftUI
import WebKit
import LocalAuthentication

struct Provider: Identifiable {
    let name: String
    let address: String
    var id: String { name }
    var url: URL { URL(string: address)! }
}

final class Browser: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    let providers = [
        Provider(name: "ChatGPT", address: "https://chatgpt.com/"),
        Provider(name: "Gemini", address: "https://gemini.google.com/"),
        Provider(name: "DeepSeek", address: "https://chat.deepseek.com/"),
        Provider(name: "Алиса", address: "https://alice.yandex.ru/"),
        Provider(name: "Grok", address: "https://grok.com/")
    ]
    @Published var index = 0
    @Published var notice = ""
    private var views: [Int: WKWebView] = [:]
    var web: WKWebView {
        if let existing = views[index] { return existing }
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        let view = WKWebView(frame: .zero, configuration: config)
        view.navigationDelegate = self
        view.uiDelegate = self
        view.allowsBackForwardNavigationGestures = true
        views[index] = view
        view.load(URLRequest(url: providers[index].url))
        return view
    }
    func stopMedia() {
        for view in views.values { view.setAllMediaPlaybackSuspended(true, completionHandler: nil); view.closeAllMediaPresentations(completionHandler: nil) }
    }
    func resumeMedia() { web.setAllMediaPlaybackSuspended(false, completionHandler: nil) }
    func select(_ value: Int) { stopMedia(); index = value; resumeMedia() }
    func home() { web.load(URLRequest(url: providers[index].url)) }
    func insert(_ symbol: String) {
        guard web.url?.host == providers[index].url.host else { notice = "Откройте чат выбранной нейросети."; return }
        let js = """
        (function(t){
        const s={'chatgpt.com':'#prompt-textarea','gemini.google.com':'rich-textarea [contenteditable=true],.ql-editor[contenteditable=true]','chat.deepseek.com':'textarea','alice.yandex.ru':'textarea,[contenteditable=true][role=textbox]','grok.com':'textarea,[contenteditable=true][role=textbox]'};
        const e=[...document.querySelectorAll(s[location.hostname]||'nothing')].filter(x=>x.getClientRects().length&&!x.disabled&&!x.readOnly&&!x.closest('[role=dialog],[aria-modal=true],[class*=feedback],[data-testid*=feedback]')).sort((a,b)=>b.getBoundingClientRect().bottom-a.getBoundingClientRect().bottom)[0];
        if(!e)return false;
        e.focus();
        if(e.tagName==='TEXTAREA'){e.setSelectionRange(e.value.length,e.value.length);}
        else{const r=document.createRange();r.selectNodeContents(e);r.collapse(false);const q=getSelection();q.removeAllRanges();q.addRange(r);}
        return document.execCommand('insertText',false,' '+t+' ');
        })(\(String(reflecting: symbol)))
        """
        web.evaluateJavaScript(js) { result, _ in
            if (result as? Bool) != true { self.notice = "Не удалось вставить символ. Скопируйте его вручную: " + symbol }
        }
    }
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil, navigationAction.request.url?.scheme == "https" { webView.load(navigationAction.request) }
        return nil
    }
}

struct WebPanel: UIViewRepresentable {
    let web: WKWebView
    func makeUIView(context: Context) -> WKWebView { web }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct ContentView: View {
    @StateObject private var browser = Browser()
    @Environment(\.scenePhase) private var phase
    @State private var locked = true
    @State private var authenticating = false
    @State private var error = ""
    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                HStack {
                    Button { if browser.web.canGoBack { browser.web.goBack() } } label: { Image(systemName: "chevron.left") }
                    Button { browser.home() } label: { Image(systemName: "house") }
                    Spacer()
                    Menu(browser.providers[browser.index].name) {
                        ForEach(browser.providers.indices, id: \.self) { i in Button(browser.providers[i].name) { browser.select(i) } }
                    }
                    Spacer()
                    if let url = browser.web.url { ShareLink(item: url) }
                    Button { browser.stopMedia(); locked = true } label: { Image(systemName: "lock") }
                }.padding(12)
                WebPanel(web: browser.web).id(browser.index)
                HStack(spacing: 0) {
                    ForEach(Array(zip(["☺","⚖","⚔","◎","⚙","✦"],["Диалог","Эксперт","Спор","Цель","Мастерская","Горизонт"])), id: \.0) { item in
                        Button { browser.insert(item.0) } label: { VStack { Text(item.0).font(.title2); Text(item.1).font(.system(size: 9)) }.frame(maxWidth: .infinity) }
                    }
                }.padding(.vertical, 8)
            }.disabled(locked).accessibilityHidden(locked)
            if locked {
                Color.black.ignoresSafeArea()
                VStack(spacing: 24) {
                    Image(systemName: "shield.lefthalf.filled").font(.system(size: 100)).foregroundColor(.yellow)
                    Text("СОКРАТ · OBSIDIAN").font(.title2).foregroundColor(.white)
                    Button("Разблокировать") { unlock() }.buttonStyle(.borderedProminent).tint(.orange)
                    Text(error).font(.footnote).foregroundColor(.white)
                }
            }
        }
        .onAppear { unlock() }
        .onChange(of: phase) { value in
            if value == .background { browser.stopMedia(); locked = true }
            if value == .active && locked { unlock() }
        }
        .alert("Сократ", isPresented: Binding(get: { !browser.notice.isEmpty }, set: { if !$0 { browser.notice = "" } })) { Button("OK") { browser.notice = "" } } message: { Text(browser.notice) }
    }
    private func unlock() {
        guard !authenticating else { return }
        let context = LAContext()
        var failure: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &failure) else { error = "Настройте код-пароль или биометрию устройства."; return }
        authenticating = true
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Разблокировать Сократ") { success, _ in
            DispatchQueue.main.async {
                authenticating = false
                if success { locked = false; error = ""; browser.resumeMedia() }
                else { error = "Разблокировка отменена или недоступна." }
            }
        }
    }
}

@main struct SocratesApp: App {
    var body: some Scene { WindowGroup { ContentView() } }
}
