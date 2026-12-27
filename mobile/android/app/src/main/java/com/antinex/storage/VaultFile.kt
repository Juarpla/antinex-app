package com.antinex.storage

import android.os.Build
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.system.Os
import java.io.File
import java.io.FileOutputStream
import java.security.KeyStore
import java.security.SecureRandom
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

// Keystore authenticates one unwrap per visit. The data key exists only for the open session.
class VaultFile(private val file: File) {
  private companion object {
    const val ALIAS = "com.antinex.vault.wrap.v1"
    const val GCM = "AES/GCM/NoPadding"
    const val WRAP_BYTES = 12 + 32 + 16
    val MAGIC = "AXV1".toByteArray()
  }

  class LostKey : Exception()

  private fun wrappingKey(): SecretKey {
    val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
    (store.getKey(ALIAS, null) as? SecretKey)?.let { return it }
    if (file.exists()) throw LostKey()
    val spec = KeyGenParameterSpec.Builder(ALIAS,
      KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
      .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
      .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
      .setKeySize(256)
      .setUserAuthenticationRequired(true)
    if (Build.VERSION.SDK_INT >= 30) {
      spec.setUserAuthenticationParameters(0,
        KeyProperties.AUTH_DEVICE_CREDENTIAL or KeyProperties.AUTH_BIOMETRIC_STRONG)
    } else {
      @Suppress("DEPRECATION")
      spec.setUserAuthenticationValidityDurationSeconds(15)
    }
    return KeyGenerator.getInstance("AES", "AndroidKeyStore").run {
      init(spec.build())
      generateKey()
    }
  }

  inner class Request {
    private val bytes = if (file.exists()) {
      require(file.length() in 92L..1_048_668L)
      file.readBytes().also { require(it.copyOf(4).contentEquals(MAGIC)) }
    } else null

    private val key = wrappingKey()

    fun cipher(): Cipher = Cipher.getInstance(GCM).apply {
      if (bytes == null) init(Cipher.ENCRYPT_MODE, key)
      else init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, bytes, 4, 12))
    }

    fun open(authenticated: Cipher): Session {
      authenticated.updateAAD(MAGIC)
      if (bytes == null) {
        val secret = ByteArray(32).also { SecureRandom().nextBytes(it) }
        return Session(secret, authenticated.iv + authenticated.doFinal(secret))
      }
      val wrapped = bytes.copyOfRange(4, 4 + WRAP_BYTES)
      val secret = authenticated.doFinal(wrapped, 12, WRAP_BYTES - 12)
      return Session(secret, wrapped)
    }

    fun read(session: Session): String {
      val data = bytes ?: return ""
      val offset = 4 + WRAP_BYTES
      return Cipher.getInstance(GCM).run {
        init(Cipher.DECRYPT_MODE, SecretKeySpec(session.secret, "AES"),
          GCMParameterSpec(128, data, offset, 12))
        updateAAD(MAGIC + session.wrapped)
        doFinal(data, offset + 12, data.size - offset - 12).decodeToString(throwOnInvalidSequence = true)
      }
    }
  }

  inner class Session(val secret: ByteArray, val wrapped: ByteArray) {
    fun clear() = secret.fill(0)

    fun write(payload: String) {
      val data = payload.toByteArray()
      require(data.size in 1..1_048_576)
      val cipher = Cipher.getInstance(GCM)
      cipher.init(Cipher.ENCRYPT_MODE, SecretKeySpec(secret, "AES"))
      val header = MAGIC + wrapped
      cipher.updateAAD(header)
      val sealed = cipher.doFinal(data)
      val temp = File(file.parentFile, "vault.tmp")
      try {
        FileOutputStream(temp).use {
          it.write(header)
          it.write(cipher.iv)
          it.write(sealed)
          it.fd.sync()
        }
        Os.rename(temp.path, file.path)
      } finally {
        temp.delete()
      }
    }
  }
}
