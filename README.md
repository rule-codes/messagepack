# messagepack

Use this package when you need to read or write MessagePack, the binary format specified at msgpack.org: the MessagePack product gives you MessagePack.Value, which you decode from bytes with MessagePack.Value(decoding:) and encode with .bytes.

Class: standard.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/messagepack", branch: "main")`
- `.product(name: "MessagePack", package: "messagepack")`

Module `Either` here has the same name as the one of pointfreeco/swift-prelude; to use both, write:

`.product(name: "Either", package: "swift-prelude", moduleAliases: ["Either": "PointFreeEither"])`

Module `Tagged` here has the same name as the one of pointfreeco/swift-tagged; to use both, write:

`.product(name: "Tagged", package: "swift-tagged", moduleAliases: ["Tagged": "PointFreeTagged"])`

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
