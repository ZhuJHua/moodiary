import 'package:flutter/services.dart' show TextInputAction;
import 'package:mui/mui.dart';
import 'package:mui_example/kit.dart';

class Inputs extends StatefulWidget {
  const Inputs({super.key});

  @override
  State<Inputs> createState() => _InputsState();
}

class _InputsState extends State<Inputs> {
  var _switch = true;
  final _filled = TextEditingController(text: '已有内容，可以清空');
  final _readOnly = TextEditingController(text: 'moodiary://sync/842910');

  @override
  void dispose() {
    _filled.dispose();
    _readOnly.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DemoPage(
    sections: [
      Section(
        'MField',
        children: [
          const MField(label: '标题', hintText: '单行'),
          MField(label: '带清空', controller: _filled),
          const MField(
            hintText: '搜索',
            leading: Icon(LucideIcons.search),
            textInputAction: TextInputAction.search,
          ),
          const MField(label: '错误', hintText: '必填', errorText: '名称不能为空'),
          const MField(label: '密码', hintText: '密码', obscureText: true),
          const MField(label: '数值', hintText: '0', suffixText: 'km'),
          const MField(label: '字数', hintText: '最多 20 字', maxLength: 20),
          const MField(label: '禁用', hintText: '不可编辑', enabled: false),
          MField(label: '只读', controller: _readOnly, readOnly: true),
          const MField(label: '多行', hintText: '多行输入', maxLines: 4),
          const MField(hintText: 'plain 样式', variant: MFieldVariant.plain),
        ],
      ),
      Section(
        '表单',
        children: [
          const MFormSection('分组'),
          MSwitchField(
            label: '自动保存',
            value: _switch,
            onChanged: (next) => setState(() => _switch = next),
          ),
          MDangerRow(label: '删除分类', onPressed: () => say('danger')),
        ],
      ),
      const Section(
        '只读选择',
        children: [
          MSelectionArea(
            child: Text(
              '桌面端可以拖选、双击选词、三击选段，右键复制；移动端长按出选择手柄。'
              'The quick brown fox jumps over the lazy dog.',
            ),
          ),
        ],
      ),
      Section(
        'LockPinPad',
        children: [
          Center(
            child: LockPinPad(
              title: '输入密码',
              showBiometric: true,
              autofocus: false,
              onCompleted: (pin) async => say('pin ${pin.length} 位'),
            ),
          ),
        ],
      ),
    ],
  );
}
