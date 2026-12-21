# messagepack

Use this package when you need to read or write MessagePack, the binary format specified at msgpack.org, and import the Msgpack Messagepack product, whose types live under Msgpack.MessagePack, the format under its home msgpack.org.

Class: standard.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/messagepack", branch: "main")`
- `.product(name: "MessagePack", package: "messagepack")`

## Products

- `MessagePack` (library)

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### MessagePack

- `MessagePack` (enum)
- `MessagePack.Error` (enum)
- `MessagePack.Extension` (struct)
- `MessagePack.Integer` (struct)
- `MessagePack.Pair` (struct)
- `MessagePack.Reader` (struct)
- `MessagePack.Timestamp` (struct)
- `MessagePack.Timestamp.Error` (enum)
- `MessagePack.Token` (enum)
- `MessagePack.Value` (enum)
- `MessagePack.Value.Error` (enum)
