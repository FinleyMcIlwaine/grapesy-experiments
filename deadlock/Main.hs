{-# LANGUAGE DataKinds #-}
{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE OverloadedStrings #-}
{-# LANGUAGE TypeFamilies #-}

module Main where

import Control.Monad.Fix
import Data.ByteString.Lazy qualified as Lazy
import Data.Default
import Network.GRPC.Client qualified as GRPC
import Network.GRPC.Client.StreamType.IO qualified as GRPC
import Network.GRPC.Common qualified as GRPC
import Network.GRPC.Common.Binary qualified as GRPC
import Network.GRPC.Server.Run qualified as GRPC
import Network.GRPC.Server.StreamType qualified as GRPC
import System.Environment

-- | RPC from client to proxy
type TestRPC1 = GRPC.RawRpc "test" "test1"

-- | RPC from proxy to upstream server
type TestRPC2 = GRPC.RawRpc "test" "test2"

type instance GRPC.RequestMetadata TestRPC1 = GRPC.NoMetadata
type instance GRPC.ResponseInitialMetadata TestRPC1 = GRPC.NoMetadata
type instance GRPC.ResponseTrailingMetadata TestRPC1 = GRPC.NoMetadata
type instance GRPC.RequestMetadata TestRPC2 = GRPC.NoMetadata
type instance GRPC.ResponseInitialMetadata TestRPC2 = GRPC.NoMetadata
type instance GRPC.ResponseTrailingMetadata TestRPC2 = GRPC.NoMetadata

main :: IO ()
main = do
    getArgs >>= \case
        "client" : _ ->
            GRPC.withConnection def (GRPC.ServerInsecure $ GRPC.Address "127.0.0.1" 7220 Nothing) $ \conn -> do
                GRPC.serverStreaming conn (GRPC.rpc @TestRPC1) "" $ \recv -> do
                    fix $ \loop -> do
                        recv >>= \case
                            GRPC.NextElem bs -> do
                                print $ Lazy.unpack bs
                                loop
                            GRPC.NoNextElem ->
                                putStrLn "done"
        "proxy" : _ ->
            GRPC.withConnection def (GRPC.ServerInsecure $ GRPC.Address "127.0.0.1" 7221 Nothing) $ \conn -> do
                GRPC.runServerWithHandlers
                    def
                    (GRPC.ServerConfig (Just $ GRPC.InsecureConfig (Just "0.0.0.0") 7220) Nothing)
                    $ GRPC.fromMethods
                    $ GRPC.Method
                        ( GRPC.mkServerStreaming @TestRPC1 $ \inp send -> do
                            GRPC.serverStreaming conn (GRPC.rpc @TestRPC2) "" $ \recv -> do
                                fix $ \loop -> do
                                    recv >>= \case
                                        GRPC.NextElem bs -> do
                                            send $ GRPC.NextElem bs
                                            loop
                                        GRPC.NoNextElem -> do
                                            putStrLn "done forwarding"
                                            send GRPC.NoNextElem
                        )
                        GRPC.NoMoreMethods
        "server" : _ ->
            GRPC.runServerWithHandlers
                def
                (GRPC.ServerConfig (Just $ GRPC.InsecureConfig (Just "0.0.0.0") 7221) Nothing)
                $ GRPC.fromMethods
                $ GRPC.Method
                    ( GRPC.mkServerStreaming @TestRPC2 $ \inp send -> do
                        fix $ \loop -> do
                            send $
                                GRPC.NextElem $
                                    Lazy.pack $
                                        replicate (1024 * 256) 0
                            loop
                    )
                    GRPC.NoMoreMethods
        _ ->
            error "run as \"client\" or \"server\""
