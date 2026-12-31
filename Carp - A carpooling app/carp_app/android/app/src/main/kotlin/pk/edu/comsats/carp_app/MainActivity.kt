package pk.edu.comsats.carp_app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        // The backend sends to this channel. High importance: the message pops up with a sound.
        val rides = NotificationChannel("rides", "Your rides", NotificationManager.IMPORTANCE_HIGH)
        rides.description = "New requests, accepted and cancelled rides"
        getSystemService(NotificationManager::class.java).createNotificationChannel(rides)
    }
}
