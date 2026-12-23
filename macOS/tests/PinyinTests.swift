import Foundation

@main
enum PinyinTests {
    static func main() {
        for text in ["字", "银行", "巧克力", "银行卡"] {
            precondition(Pinyin.isSingleWord(text), text)
        }
        for text in ["我爱你", "银行。", "天气很好", "在学习任何一门语言的前30分钟里"] {
            precondition(!Pinyin.isSingleWord(text), text)
        }
        precondition(Pinyin.words.count >= 47000)
        for (word, reading) in Pinyin.words {
            precondition(word.count == reading.split(separator: " ").count)
            precondition(Pinyin.convert(word) == reading)
        }
        for (text, expected) in [
            ("银行行长在重庆听音乐，很快乐！", "yín háng háng zhǎng zài chóng qìng tīng yīn yuè，hěn kuài lè！"),
            ("我有123元。\n你好！", "wǒ yǒu 123 yuán。\nnǐ hǎo！"),
            ("南京市长江大桥", "nán jīng shì cháng jiāng dà qiáo"),
            ("校长弹钢琴", "xiào zhǎng tán gāng qín"),
            ("前30分钟里", "qián 30 fēn zhōng lǐ"),
            ("前 30 分钟里", "qián 30 fēn zhōng lǐ"),
            ("有3.5元", "yǒu 3.5 yuán"),
            ("睡觉", "shuì jiào"),
            ("重新还钱", "chóng xīn huán qián")
        ] {
            let result = Pinyin.convert(text)
            precondition(result == expected, result)
        }
        print("通过 \(Pinyin.words.count) 条词典检查和 9 组句子测试")
    }
}
