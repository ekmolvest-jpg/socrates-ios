import UIKit
import WebKit
import LocalAuthentication
import CoreLocation

@main
class App: UIResponder, UIApplicationDelegate {
 var window: UIWindow?
 func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
  let w = UIWindow(frame: UIScreen.main.bounds)
  w.rootViewController = Socrates()
  w.makeKeyAndVisible()
  window = w
  return true
 }
 func applicationDidEnterBackground(_ application: UIApplication) {
  (window?.rootViewController as? Socrates)?.lock()
 }
}
class Socrates: UIViewController, WKUIDelegate, WKNavigationDelegate, CLLocationManagerDelegate {
 let names = ["ChatGPT","Gemini","DeepSeek","Алиса","Grok","Pepper"]
 let urls = ["https://chatgpt.com/","https://gemini.google.com/","https://chat.deepseek.com/","https://alice.yandex.ru/","https://grok.com/","https://pepper.ru/"]
 let gold = UIColor(red:0.85,green:0.65,blue:0.32,alpha:1)
 let holder = UIView()
 let cover = UIView()
 let titleLabel = UILabel()
 let gps = CLLocationManager()
 var current = 0
 var web: WKWebView?
 var last: [Int:URL] = [:]
 var locked = true
 var authenticating = false
 var locating = false
 override func viewDidLoad() {
  super.viewDidLoad()
  view.backgroundColor = .black
  current = min(max(UserDefaults.standard.integer(forKey:"provider"),0),names.count-1)
  gps.delegate = self
  let stack = UIStackView()
  stack.axis = .vertical
  stack.spacing = 4
  stack.translatesAutoresizingMaskIntoConstraints = false
  view.addSubview(stack)
  NSLayoutConstraint.activate([stack.topAnchor.constraint(equalTo:view.safeAreaLayoutGuide.topAnchor),stack.bottomAnchor.constraint(equalTo:view.keyboardLayoutGuide.topAnchor),stack.leadingAnchor.constraint(equalTo:view.safeAreaLayoutGuide.leadingAnchor),stack.trailingAnchor.constraint(equalTo:view.safeAreaLayoutGuide.trailingAnchor)])
  titleLabel.textColor = gold
  titleLabel.textAlignment = .center
  stack.addArrangedSubview(titleLabel)
  stack.addArrangedSubview(holder)
  let bar = UIStackView(arrangedSubviews:[button("‹",#selector(back)),button("⌂",#selector(home)),button("☰",#selector(choose)),button("⌖",#selector(locate)),button("🔥",#selector(pepper)),button("⚙",#selector(settings))])
  bar.distribution = .fillEqually
  bar.heightAnchor.constraint(equalToConstant:42).isActive = true
  stack.addArrangedSubview(bar)
  let items = [("Спор","⚔"),("Эксперт","⚖"),("Цель","◎"),("Мастерская","⚙"),("Горизонт","✦"),("Диалог","☺")]
  for row in 0..<2 {
   let line = UIStackView()
   line.distribution = .fillEqually
   line.heightAnchor.constraint(equalToConstant:34).isActive = true
   for (name,symbol) in items[(row*3)..<(row*3+3)] {
    let b = UIButton(type:.system)
    b.setTitle(name,for:.normal)
    b.setTitleColor(gold,for:.normal)
    b.titleLabel?.font = .systemFont(ofSize:13)
    b.addAction(UIAction { [weak self] _ in self?.insert(symbol) },for:.touchUpInside)
    line.addArrangedSubview(b)
   }
   stack.addArrangedSubview(line)
  }
  cover.backgroundColor = .black
  cover.translatesAutoresizingMaskIntoConstraints = false
  view.addSubview(cover)
  NSLayoutConstraint.activate([cover.topAnchor.constraint(equalTo:view.topAnchor),cover.bottomAnchor.constraint(equalTo:view.bottomAnchor),cover.leadingAnchor.constraint(equalTo:view.leadingAnchor),cover.trailingAnchor.constraint(equalTo:view.trailingAnchor)])
  let mark = UILabel()
  mark.text = "СОКРАТ · OBSIDIAN"
  mark.textColor = gold
  mark.textAlignment = .center
  let unlock = button("Разблокировать",#selector(auth))
  let panel = UIStackView(arrangedSubviews:[mark,unlock])
  panel.axis = .vertical
  panel.spacing = 30
  panel.translatesAutoresizingMaskIntoConstraints = false
  cover.addSubview(panel)
  NSLayoutConstraint.activate([panel.centerXAnchor.constraint(equalTo:cover.centerXAnchor),panel.centerYAnchor.constraint(equalTo:cover.centerYAnchor)])
 }
 func button(_ title:String,_ action:Selector)->UIButton {
  let b = UIButton(type:.system)
  b.setTitle(title,for:.normal)
  b.setTitleColor(gold,for:.normal)
  b.titleLabel?.font = .systemFont(ofSize:19)
  b.addTarget(self,action:action,for:.touchUpInside)
  return b
 }
 @objc func auth() {
  guard locked,!authenticating else {return}
  let c = LAContext()
  var error:NSError?
  guard c.canEvaluatePolicy(.deviceOwnerAuthentication,error:&error) else {alert("Включите код-пароль iPhone.");return}
  authenticating = true
  c.evaluatePolicy(.deviceOwnerAuthentication,localizedReason:"Доступ к Сократу") { [weak self] ok,_ in
   DispatchQueue.main.async {
    guard let self = self else {return}
    self.authenticating = false
    if ok {self.locked = false;self.cover.isHidden = true;self.open()}
   }
  }
 }
 func discard() {
  if let w = web {
   if let u = w.url,u.scheme == "https",u.host == URL(string:urls[current])?.host {last[current] = u}
   w.setMicrophoneCaptureState(.none,completionHandler:nil)
   w.setCameraCaptureState(.none,completionHandler:nil)
   w.stopLoading()
   w.removeFromSuperview()
  }
  web = nil
 }
 func lock() {
  locked = true
  locating = false
  gps.stopUpdatingLocation()
  discard()
  cover.isHidden = false
 }
 func open() {
  guard !locked else {return}
  discard()
  let c = WKWebViewConfiguration()
  c.websiteDataStore = .default()
  c.allowsInlineMediaPlayback = true
  let w = WKWebView(frame:.zero,configuration:c)
  w.uiDelegate = self
  w.navigationDelegate = self
  w.allowsBackForwardNavigationGestures = true
  w.translatesAutoresizingMaskIntoConstraints = false
  holder.addSubview(w)
  NSLayoutConstraint.activate([w.topAnchor.constraint(equalTo:holder.topAnchor),w.bottomAnchor.constraint(equalTo:holder.bottomAnchor),w.leadingAnchor.constraint(equalTo:holder.leadingAnchor),w.trailingAnchor.constraint(equalTo:holder.trailingAnchor)])
  web = w
  titleLabel.text = "Сократ · "+names[current]
  if let u = last[current] ?? URL(string:urls[current]) {w.load(URLRequest(url:u))}
 }
 func select(_ i:Int) {discard();current=i;UserDefaults.standard.set(i,forKey:"provider");open()}
 @objc func back() {if !locked {web?.goBack()}}
 @objc func home() {if !locked,let u=URL(string:urls[current]) {web?.load(URLRequest(url:u))}}
 @objc func pepper() {if !locked {select(5)}}
 @objc func choose() {
  guard !locked else {return}
  let a = UIAlertController(title:"Нейросеть",message:nil,preferredStyle:.actionSheet)
  for (i,n) in names.enumerated() {a.addAction(UIAlertAction(title:n,style:.default){[weak self] _ in self?.select(i)})}
  a.addAction(UIAlertAction(title:"Отмена",style:.cancel))
  sheet(a)
 }
 @objc func settings() {
  guard !locked else {return}
  let a = UIAlertController(title:"Сократ 0.1.0",message:nil,preferredStyle:.actionSheet)
  a.addAction(UIAlertAction(title:"Заблокировать",style:.default){[weak self] _ in self?.lock()})
  a.addAction(UIAlertAction(title:"Обновить",style:.default){[weak self] _ in self?.web?.reload()})
  a.addAction(UIAlertAction(title:"Поделиться ссылкой",style:.default){[weak self] _ in
   guard let self=self,let u=self.web?.url else{return}
   let share=UIActivityViewController(activityItems:[u],applicationActivities:nil)
   share.popoverPresentationController?.sourceView=self.view
   self.present(share,animated:true)
  })
  a.addAction(UIAlertAction(title:"Отмена",style:.cancel))
  sheet(a)
 }
 func sheet(_ a:UIAlertController) {a.popoverPresentationController?.sourceView=view;present(a,animated:true)}
 func alert(_ message:String) {
  let a=UIAlertController(title:"Сократ",message:message,preferredStyle:.alert)
  a.addAction(UIAlertAction(title:"OK",style:.default))
  present(a,animated:true)
 }
 func insert(_ s:String) {
  guard !locked,current<5,let w=web,w.url?.host==URL(string:urls[current])?.host,w.url?.scheme=="https" else{return}
  guard let d=try? JSONSerialization.data(withJSONObject:[s]),let t=String(data:d,encoding:.utf8) else{return}
  let js = """
  (()=>{const t=\(t)[0];const a=[...document.querySelectorAll('#prompt-textarea,textarea,[contenteditable=true][role=textbox],div.ProseMirror[contenteditable=true]')].filter(e=>e.getClientRects().length&&!e.disabled&&!e.readOnly&&!e.closest('[role=dialog],[aria-modal=true],[class*=feedback]'));const e=a.sort((a,b)=>b.getBoundingClientRect().bottom-a.getBoundingClientRect().bottom)[0];if(!e)return false;e.focus();if(e.tagName==='TEXTAREA'){e.setSelectionRange(e.value.length,e.value.length)}else{const r=document.createRange();r.selectNodeContents(e);r.collapse(false);const s=window.getSelection();s.removeAllRanges();s.addRange(r)}return document.execCommand('insertText',false,' '+t+' ')})()
  """
  w.evaluateJavaScript(js){[weak self,weak w] result,_ in
   guard let self=self,let w=w,self.web===w,!self.locked else{return}
   if (result as? Bool) != true {UIPasteboard.general.string=s;self.alert("Скопировано. Вставьте в поле чата.")}
  }
 }
 @objc func locate() {
  guard !locked else{return}
  locating=true
  if gps.authorizationStatus == .notDetermined {gps.requestWhenInUseAuthorization()}
  else if gps.authorizationStatus == .authorizedWhenInUse || gps.authorizationStatus == .authorizedAlways {gps.requestLocation()}
  else {locating=false;alert("Разрешите геопозицию в настройках.")}
 }
 func locationManagerDidChangeAuthorization(_ manager:CLLocationManager) {
  if locating && !locked && (manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways) {manager.requestLocation()}
 }
 func locationManager(_ manager:CLLocationManager,didUpdateLocations points:[CLLocation]) {
  guard locating,!locked,let p=points.last else{return}
  locating=false
  let s=String(format:"Где я? Координаты: %.6f, %.6f. Погрешность: %.0f м. Найди адрес и полезные места в радиусе 1 км.",p.coordinate.latitude,p.coordinate.longitude,p.horizontalAccuracy)
  let a=UIAlertController(title:"Передать координаты?",message:s,preferredStyle:.alert)
  a.addAction(UIAlertAction(title:"Отмена",style:.cancel))
  a.addAction(UIAlertAction(title:"Вставить",style:.default){[weak self] _ in self?.insert(s)})
  present(a,animated:true)
 }
 func locationManager(_ manager:CLLocationManager,didFailWithError error:Error){locating=false;if !locked {alert("Геопозиция недоступна.")}}
 func webView(_ webView:WKWebView,requestMediaCapturePermissionFor origin:WKSecurityOrigin,initiatedByFrame frame:WKFrameInfo,type:WKMediaCaptureType,decisionHandler:@escaping(WKPermissionDecision)->Void){
  decisionHandler(!locked && current<5 && webView===web && origin.protocol=="https" && origin.host==URL(string:urls[current])?.host && type == .microphone ? .prompt : .deny)
 }
 func webView(_ webView:WKWebView,decidePolicyFor action:WKNavigationAction,decisionHandler:@escaping(WKNavigationActionPolicy)->Void){
  decisionHandler(["https","about","blob","data"].contains(action.request.url?.scheme ?? "") ? .allow : .cancel)
 }
 func webView(_ webView:WKWebView,createWebViewWith configuration:WKWebViewConfiguration,for action:WKNavigationAction,windowFeatures:WKWindowFeatures)->WKWebView?{
  if action.targetFrame==nil,action.request.url?.scheme=="https" {webView.load(action.request)}
  return nil
 }
}
