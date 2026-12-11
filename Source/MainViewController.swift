import UIKit

/// 厘查 · 个人信息泄露查询（原生版）
/// 直接调用嘉林数据公开 API：https://api.garinasset.com/leak-check/dig/masking
/// 查询结果由服务端脱敏返回，本 App 不存储、不上传任何查询内容。
class MainViewController: UIViewController, UITextFieldDelegate {

    private let apiBase = "https://api.garinasset.com/leak-check"

    // 结果字段（key -> 中文名）
    private let fields: [(String, String)] = [
        ("id", "身份证"), ("name", "姓名"), ("receiver", "收件人"), ("nickname", "昵称"),
        ("phone", "电话"), ("email", "邮箱"), ("qq", "QQ"), ("weibo", "微博"),
        ("address", "地址"), ("car", "车辆"), ("contact", "联系人"), ("company", "公司"),
    ]

    private let scrollView = UIScrollView()
    private let contentView = UIView()
    private let typeControl = UISegmentedControl(items: ["手机号", "身份证", "邮箱", "QQ"])
    private let input = UITextField()
    private let queryBtn = UIButton(type: .system)
    private let loading = UIActivityIndicatorView(style: .medium)
    private let countLabel = UILabel()
    private let resultStack = UIStackView()
    private let resultTitle = UILabel()
    private let emptyHint = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.systemGroupedBackground
        title = "厘查"
        buildUI()
        fetchCount()
    }

    // MARK: - UI

    private func buildUI() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        contentView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)
        scrollView.addSubview(contentView)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            contentView.topAnchor.constraint(equalTo: scrollView.topAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
        ])

        // 头部
        let header = UIView()
        header.translatesAutoresizingMaskIntoConstraints = false
        header.backgroundColor = UIColor(white: 0.08, alpha: 1.0)
        let logo = UILabel()
        logo.text = "厘 查"
        logo.textColor = .white
        logo.font = .boldSystemFont(ofSize: 34)
        logo.textAlignment = .center
        let desc = UILabel()
        desc.text = "检测你的信息是否出现在泄露数据库中"
        desc.textColor = UIColor(white: 0.75, alpha: 1)
        desc.font = .systemFont(ofSize: 13)
        desc.textAlignment = .center
        countLabel.text = "正在读取记录数…"
        countLabel.textColor = UIColor(white: 0.6, alpha: 1)
        countLabel.font = .systemFont(ofSize: 12)
        countLabel.textAlignment = .center

        let hstack = UIStackView(arrangedSubviews: [logo, desc, countLabel])
        hstack.axis = .vertical
        hstack.spacing = 8
        hstack.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(hstack)
        NSLayoutConstraint.activate([
            hstack.topAnchor.constraint(equalTo: header.topAnchor, constant: 28),
            hstack.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            hstack.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            hstack.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -24),
        ])

        // 查询卡片
        let card = UIView()
        card.backgroundColor = .secondarySystemGroupedBackground
        card.layer.cornerRadius = 14
        card.translatesAutoresizingMaskIntoConstraints = false

        typeControl.selectedSegmentIndex = 0
        typeControl.translatesAutoresizingMaskIntoConstraints = false

        input.placeholder = "输入手机号 / 身份证 / 邮箱 / QQ"
        input.borderStyle = .roundedRect
        input.returnKeyType = .search
        input.autocapitalizationType = .none
        input.autocorrectionType = .no
        input.textContentType = .telephoneNumber
        input.delegate = self
        input.translatesAutoresizingMaskIntoConstraints = false

        queryBtn.setTitle("查询", for: .normal)
        queryBtn.titleLabel?.font = .boldSystemFont(ofSize: 17)
        queryBtn.backgroundColor = UIColor(red: 0.12, green: 0.35, blue: 0.86, alpha: 1)
        queryBtn.setTitleColor(.white, for: .normal)
        queryBtn.layer.cornerRadius = 12
        queryBtn.addTarget(self, action: #selector(doQuery), for: .touchUpInside)
        queryBtn.translatesAutoresizingMaskIntoConstraints = false

        loading.hidesWhenStopped = true
        loading.translatesAutoresizingMaskIntoConstraints = false

        let cstack = UIStackView(arrangedSubviews: [typeControl, input, queryBtn])
        cstack.axis = .vertical
        cstack.spacing = 14
        cstack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(cstack)
        card.addSubview(loading)
        NSLayoutConstraint.activate([
            cstack.topAnchor.constraint(equalTo: card.topAnchor, constant: 18),
            cstack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            cstack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            cstack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -18),
            queryBtn.heightAnchor.constraint(equalToConstant: 46),
            loading.centerYAnchor.constraint(equalTo: queryBtn.centerYAnchor),
            loading.trailingAnchor.constraint(equalTo: queryBtn.trailingAnchor, constant: -16),
        ])

        // 结果区
        resultTitle.text = "查询结果"
        resultTitle.font = .boldSystemFont(ofSize: 17)
        resultTitle.isHidden = true

        resultStack.axis = .vertical
        resultStack.spacing = 8
        resultStack.translatesAutoresizingMaskIntoConstraints = false

        emptyHint.text = "你有权了解你的数据处于何种状态。"
        emptyHint.font = .systemFont(ofSize: 13)
        emptyHint.textColor = .secondaryLabel
        emptyHint.textAlignment = .center
        emptyHint.numberOfLines = 0

        let note = UILabel()
        note.text = "所有结果由服务端脱敏显示 · 不记录查询内容"
        note.font = .systemFont(ofSize: 11)
        note.textColor = .tertiaryLabel
        note.textAlignment = .center

        let main = UIStackView(arrangedSubviews: [card, resultTitle, resultStack, emptyHint, note])
        main.axis = .vertical
        main.spacing = 18
        main.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(header)
        contentView.addSubview(main)
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: contentView.topAnchor),
            header.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            main.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 20),
            main.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            main.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            main.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -30),
        ])

        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        view.addGestureRecognizer(tap)
    }

    @objc private func dismissKeyboard() { view.endEditing(true) }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        dismissKeyboard()
        doQuery()
        return true
    }

    // MARK: - 网络

    private func fetchCount() {
        guard let url = URL(string: apiBase + "/") else { return }
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let data = data, let s = String(data: data, encoding: .utf8) else { return }
            DispatchQueue.main.async {
                self?.countLabel.text = "已收录 \(s) 条泄漏记录"
            }
        }.resume()
    }

    private func detectType() -> String {
        switch typeControl.selectedSegmentIndex {
        case 0: return "phone"
        case 1: return "id"
        case 2: return "email"
        case 3: return "qq"
        default: return "phone"
        }
    }

    @objc private func doQuery() {
        let q = input.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !q.isEmpty else {
            showMessage("请输入要查询的信息")
            return
        }
        dismissKeyboard()
        loading.startAnimating()
        queryBtn.isEnabled = false
        resultStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        resultTitle.isHidden = true
        emptyHint.isHidden = true

        let type = detectType()
        guard let url = URL(string: apiBase + "/dig/masking") else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 30
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["type": type, "q": q])

        URLSession.shared.dataTask(with: req) { [weak self] data, resp, error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.loading.stopAnimating()
                self.queryBtn.isEnabled = true
                if let error = error {
                    self.showMessage("查询失败：\(error.localizedDescription)")
                    return
                }
                guard let http = resp as? HTTPURLResponse, http.statusCode == 200,
                      let data = data else {
                    self.showMessage("服务返回异常，请稍后再试")
                    return
                }
                let jsonOpt = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
                guard let json = jsonOpt else {
                    self.showMessage("服务返回异常，请稍后再试")
                    return
                }
                self.renderResult(json)
            }
        }.resume()
    }

    // MARK: - 结果渲染

    private func renderResult(_ json: [String: Any]) {
        var rows: [(String, [String])] = []
        for (key, label) in fields {
            if let arr = json[key] as? [String], !arr.isEmpty {
                rows.append((label, arr))
            }
        }
        let sources = json["source"] as? [String] ?? []

        resultTitle.isHidden = false
        if rows.isEmpty && sources.isEmpty {
            emptyHint.text = "未查询到相关泄露记录"
            emptyHint.isHidden = false
            return
        }

        for (label, values) in rows {
            let box = UIView()
            box.backgroundColor = .secondarySystemGroupedBackground
            box.layer.cornerRadius = 10
            let lab = UILabel()
            lab.text = label
            lab.font = .systemFont(ofSize: 12)
            lab.textColor = .secondaryLabel
            let val = UILabel()
            val.text = values.joined(separator: "  ·  ")
            val.font = .systemFont(ofSize: 15, weight: .medium)
            val.numberOfLines = 0
            let st = UIStackView(arrangedSubviews: [lab, val])
            st.axis = .vertical
            st.spacing = 4
            st.translatesAutoresizingMaskIntoConstraints = false
            box.addSubview(st)
            NSLayoutConstraint.activate([
                st.topAnchor.constraint(equalTo: box.topAnchor, constant: 10),
                st.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12),
                st.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12),
                st.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -10),
            ])
            resultStack.addArrangedSubview(box)
        }

        if !sources.isEmpty {
            let box = UIView()
            box.backgroundColor = UIColor(red: 0.12, green: 0.35, blue: 0.86, alpha: 0.1)
            box.layer.cornerRadius = 10
            let lab = UILabel()
            lab.text = "信息来源"
            lab.font = .systemFont(ofSize: 12)
            lab.textColor = .secondaryLabel
            let val = UILabel()
            val.text = sources.joined(separator: "  ·  ")
            val.font = .systemFont(ofSize: 15, weight: .semibold)
            val.textColor = UIColor(red: 0.12, green: 0.35, blue: 0.86, alpha: 1)
            val.numberOfLines = 0
            let st = UIStackView(arrangedSubviews: [lab, val])
            st.axis = .vertical
            st.spacing = 4
            st.translatesAutoresizingMaskIntoConstraints = false
            box.addSubview(st)
            NSLayoutConstraint.activate([
                st.topAnchor.constraint(equalTo: box.topAnchor, constant: 10),
                st.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12),
                st.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12),
                st.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -10),
            ])
            resultStack.addArrangedSubview(box)
        }
    }

    private func showMessage(_ msg: String) {
        let alert = UIAlertController(title: "提示", message: msg, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "好", style: .default))
        present(alert, animated: true)
    }
}
