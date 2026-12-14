import Foundation

@main
enum DraftTests {
    static func main() {
        func suggest(_ draft: String) -> String {
            DraftProofreader.suggest(draft) { ["muinto": "muito", "tsetar": "testar", "aqui": "perto"][$0] }
        }
        precondition(suggest("ola  mundo ,vc  tambem?") == "Olá mundo, você também?")
        precondition(suggest("amanha  vou tsetar!\nnao demora") == "Amanhã vou testar!\nNão demora")
        precondition(suggest("vc gosta muinto disso") == "Você gosta muito disso")
        precondition(suggest("aqui 👩🏾‍💻 #voce @nao https://site.com/ola?vc=nao") == "Aqui 👩🏾‍💻 #voce @nao https://site.com/ola?vc=nao")
        precondition(suggest("iOS, OpenAI, API, oi@voce.com e 3,14") == "iOS, OpenAI, API, oi@voce.com e 3,14")
        precondition(suggest("Tudo bem?") == "Tudo bem?")
        precondition(suggest("") == "")
        print("Portuguese draft tests passed")
    }
}
